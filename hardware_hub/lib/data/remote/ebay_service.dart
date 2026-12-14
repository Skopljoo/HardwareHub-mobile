import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../../core/utils/format.dart';
import '../db/app_database.dart';

/// Stanje artikla za filter pretrage.
enum EbayCondition {
  used('USED', 'Korišteno'),
  newItem('NEW', 'Novo'),
  any('', 'Sve');

  const EbayCondition(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

/// eBay tržišta sa cijenama u EUR (da se mogu preračunati u KM).
const ebayMarketplaces = {
  'EBAY_DE': 'eBay Njemačka',
  'EBAY_AT': 'eBay Austrija',
  'EBAY_IT': 'eBay Italija',
  'EBAY_FR': 'eBay Francuska',
};

class EbayConfig {
  const EbayConfig({
    this.clientId = '',
    this.clientSecret = '',
    this.marketplace = 'EBAY_DE',
    this.deliveryCountry = 'BA',
    this.condition = EbayCondition.used,
  });

  final String clientId;
  final String clientSecret;
  final String marketplace;

  /// Prikazuju se samo ponude koje se šalju u ovu zemlju (ISO kod).
  final String deliveryCountry;
  final EbayCondition condition;

  bool get isConfigured => clientId.trim().isNotEmpty && clientSecret.trim().isNotEmpty;

  factory EbayConfig.fromJson(Map<String, dynamic> j) => EbayConfig(
        clientId: (j['clientId'] ?? '') as String,
        clientSecret: (j['clientSecret'] ?? '') as String,
        marketplace: (j['marketplace'] ?? 'EBAY_DE') as String,
        deliveryCountry: (j['deliveryCountry'] ?? 'BA') as String,
        condition: EbayCondition.values.firstWhere(
          (c) => c.name == j['condition'],
          orElse: () => EbayCondition.used,
        ),
      );

  Map<String, dynamic> toJson() => {
        'clientId': clientId.trim(),
        'clientSecret': clientSecret.trim(),
        'marketplace': marketplace,
        'deliveryCountry': deliveryCountry,
        'condition': condition.name,
      };
}

class EbayItem {
  const EbayItem({
    required this.title,
    required this.price,
    required this.currency,
    required this.itemUrl,
    this.imageUrl,
    this.condition,
    this.country,
    this.shippingCost,
    this.seller,
    this.isAuction = false,
  });

  final String title;
  final double price;
  final String currency;
  final String itemUrl;
  final String? imageUrl;
  final String? condition;
  final String? country;
  final double? shippingCost;
  final String? seller;
  final bool isAuction;

  /// Cijena u KM (samo za EUR tržišta).
  double? get priceKm => currency == 'EUR' ? price * Fmt.kmPerEur : null;
  double? get shippingKm => (currency == 'EUR' && shippingCost != null) ? shippingCost! * Fmt.kmPerEur : null;

  factory EbayItem.fromApi(Map<String, dynamic> j) {
    final price = j['price'] as Map<String, dynamic>? ?? const {};
    final image = j['image'] as Map<String, dynamic>?;
    final thumbs = j['thumbnailImages'] as List?;
    final location = j['itemLocation'] as Map<String, dynamic>?;
    final seller = j['seller'] as Map<String, dynamic>?;
    final shipping = (j['shippingOptions'] as List?)?.cast<Map<String, dynamic>>();
    final shipCost = shipping == null || shipping.isEmpty
        ? null
        : shipping.first['shippingCost'] as Map<String, dynamic>?;
    final buying = (j['buyingOptions'] as List?)?.cast<String>() ?? const [];
    return EbayItem(
      title: (j['title'] ?? '') as String,
      price: double.tryParse('${price['value'] ?? 0}') ?? 0,
      currency: (price['currency'] ?? 'EUR') as String,
      itemUrl: (j['itemWebUrl'] ?? '') as String,
      imageUrl: (image?['imageUrl'] ?? (thumbs != null && thumbs.isNotEmpty ? thumbs.first['imageUrl'] : null))
          as String?,
      condition: j['condition'] as String?,
      country: location?['country'] as String?,
      shippingCost: shipCost == null ? null : double.tryParse('${shipCost['value']}'),
      seller: seller?['username'] as String?,
      isAuction: buying.contains('AUCTION') && !buying.contains('FIXED_PRICE'),
    );
  }
}

class EbaySearchResult {
  const EbaySearchResult({required this.query, required this.items, required this.total, required this.config});

  final String query;
  final List<EbayItem> items;
  final int total;
  final EbayConfig config;

  List<double> get _pricesKm => items.map((i) => i.priceKm).whereType<double>().toList()..sort();
  double? get minKm => _pricesKm.isEmpty ? null : _pricesKm.first;
  double? get maxKm => _pricesKm.isEmpty ? null : _pricesKm.last;
  double? get avgKm => _pricesKm.isEmpty ? null : _pricesKm.reduce((a, b) => a + b) / _pricesKm.length;
  double? get medianKm {
    final p = _pricesKm;
    if (p.isEmpty) return null;
    final m = p.length ~/ 2;
    return p.length.isOdd ? p[m] : (p[m - 1] + p[m]) / 2;
  }
}

class EbayException implements Exception {
  const EbayException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// eBay Browse API – pretraga stvarnih ponuda (client credentials OAuth).
class EbayService {
  EbayService(this._db, {http.Client? client}) : _client = client ?? http.Client();

  final AppDatabase _db;
  final http.Client _client;

  static const _configKey = 'ebay_config';
  String? _token;
  DateTime? _tokenExpiry;
  String? _tokenFor;

  Future<EbayConfig> loadConfig() async {
    final raw = await _db.getMeta(_configKey);
    return raw == null ? const EbayConfig() : EbayConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveConfig(EbayConfig c) async {
    await _db.setMeta(_configKey, jsonEncode(c.toJson()));
    _token = null;
  }

  Future<String> _getToken(EbayConfig c) async {
    if (_token != null && _tokenFor == c.clientId && DateTime.now().isBefore(_tokenExpiry!)) return _token!;
    final basic = base64Encode(utf8.encode('${c.clientId.trim()}:${c.clientSecret.trim()}'));
    final res = await _send(() => _client.post(
          Uri.https('api.ebay.com', '/identity/v1/oauth2/token'),
          headers: {
            'Authorization': 'Basic $basic',
            'Content-Type': 'application/x-www-form-urlencoded',
          },
          body: 'grant_type=client_credentials&scope=${Uri.encodeQueryComponent('https://api.ebay.com/oauth/api_scope')}',
        ));
    if (res.statusCode != 200) {
      throw EbayException(
          'Prijava na eBay nije uspjela (HTTP ${res.statusCode}). Provjeri Client ID i Client Secret (Production keyset).');
    }
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    _token = j['access_token'] as String;
    _tokenFor = c.clientId;
    final ttl = (j['expires_in'] as num?)?.toInt() ?? 7200;
    _tokenExpiry = DateTime.now().add(Duration(seconds: ttl - 120));
    return _token!;
  }

  Future<EbaySearchResult> search(String query, {int limit = 40, EbayConfig? config}) async {
    final c = config ?? await loadConfig();
    if (!c.isConfigured) {
      throw const EbayException('eBay ključevi nisu podešeni. Otvori Postavke (ikona zupčanika) u tabu Oglasi.');
    }
    final q = query.trim();
    if (q.isEmpty) return EbaySearchResult(query: q, items: const [], total: 0, config: c);

    final token = await _getToken(c);
    final filters = <String>[
      'deliveryCountry:${c.deliveryCountry}',
      'buyingOptions:{FIXED_PRICE|AUCTION|BEST_OFFER}',
      if (c.condition.apiValue.isNotEmpty) 'conditions:{${c.condition.apiValue}}',
    ];
    final uri = Uri.https('api.ebay.com', '/buy/browse/v1/item_summary/search', {
      'q': q,
      'limit': '$limit',
      'filter': filters.join(','),
    });
    final res = await _send(() => _client.get(uri, headers: {
          'Authorization': 'Bearer $token',
          'X-EBAY-C-MARKETPLACE-ID': c.marketplace,
          'Accept': 'application/json',
        }));

    if (res.statusCode == 401) {
      _token = null;
      throw const EbayException('eBay token je istekao ili nije validan – pokušaj ponovo.');
    }
    final body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    if (res.statusCode != 200) {
      final errors = body['errors'] as List?;
      final msg = errors != null && errors.isNotEmpty ? (errors.first as Map)['message'] : 'HTTP ${res.statusCode}';
      throw EbayException('eBay greška: $msg');
    }
    final items = ((body['itemSummaries'] as List?) ?? const [])
        .map((e) => EbayItem.fromApi(Map<String, dynamic>.from(e as Map)))
        .where((i) => i.price > 0)
        .toList();
    return EbaySearchResult(
      query: q,
      items: items,
      total: (body['total'] as num?)?.toInt() ?? items.length,
      config: c,
    );
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(const Duration(seconds: 15));
    } on EbayException {
      rethrow;
    } catch (e) {
      if (kIsWeb) {
        throw const EbayException(
          'Browser je blokirao poziv prema eBayu (CORS). Pokreni aplikaciju preko pokreni_web.bat '
          '(Chrome sa --disable-web-security) ili na Androidu.',
        );
      }
      throw EbayException('Nema veze sa eBayem: $e');
    }
  }
}
