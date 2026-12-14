import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../db/app_database.dart';

class WikiSummary {
  const WikiSummary({
    required this.title,
    required this.extract,
    required this.pageUrl,
    this.imageUrl,
    this.fetchedAt,
  });

  final String title;
  final String extract;
  final String pageUrl;
  final String? imageUrl;
  final DateTime? fetchedAt;

  factory WikiSummary.fromApi(Map<String, dynamic> j) {
    final urls = j['content_urls'] as Map<String, dynamic>?;
    final desktop = urls?['desktop'] as Map<String, dynamic>?;
    final thumb = j['thumbnail'] as Map<String, dynamic>?;
    final original = j['originalimage'] as Map<String, dynamic>?;
    return WikiSummary(
      title: (j['title'] ?? '') as String,
      extract: (j['extract'] ?? '') as String,
      pageUrl: (desktop?['page'] ?? 'https://en.wikipedia.org') as String,
      imageUrl: (thumb?['source'] ?? original?['source']) as String?,
      fetchedAt: DateTime.now(),
    );
  }

  factory WikiSummary.fromCache(Map<String, dynamic> j) => WikiSummary(
        title: j['title'] as String,
        extract: j['extract'] as String,
        pageUrl: j['pageUrl'] as String,
        imageUrl: j['imageUrl'] as String?,
        fetchedAt: DateTime.fromMillisecondsSinceEpoch(j['fetchedAt'] as int),
      );

  Map<String, dynamic> toCache() => {
        'title': title,
        'extract': extract,
        'pageUrl': pageUrl,
        'imageUrl': imageUrl,
        'fetchedAt': (fetchedAt ?? DateTime.now()).millisecondsSinceEpoch,
      };
}

/// Wikipedia REST API (besplatan, bez ključa, podržava CORS).
/// Rezultati se keširaju u lokalnoj bazi 7 dana, pa rade i offline.
class WikipediaService {
  WikipediaService(this._db, {http.Client? client}) : _client = client ?? http.Client();

  final AppDatabase _db;
  final http.Client _client;

  static const _host = 'en.wikipedia.org';
  static const _cacheTtl = Duration(days: 7);

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        'Api-User-Agent': 'HardwareHub/1.0 (studentski projekat)',
        if (!kIsWeb) 'User-Agent': 'HardwareHub/1.0 (studentski projekat)',
      };

  Future<WikiSummary?> summary(String title) async {
    final key = 'wiki:$title';
    WikiSummary? cached;
    final raw = await _db.getMeta(key);
    if (raw != null) {
      cached = WikiSummary.fromCache(jsonDecode(raw) as Map<String, dynamic>);
      if (DateTime.now().difference(cached.fetchedAt!) < _cacheTtl) return cached;
    }

    try {
      var result = await _fetchSummary(title);
      if (result == null) {
        final found = await _searchTitle(title);
        if (found != null) result = await _fetchSummary(found);
      }
      if (result != null) {
        await _db.setMeta(key, jsonEncode(result.toCache()));
        return result;
      }
      return cached;
    } catch (_) {
      // bez interneta: vrati stari keš ako postoji
      if (cached != null) return cached;
      rethrow;
    }
  }

  Future<WikiSummary?> _fetchSummary(String title) async {
    final path = '/api/rest_v1/page/summary/${Uri.encodeComponent(title.replaceAll(' ', '_'))}';
    final res = await _client.get(Uri.parse('https://$_host$path'), headers: _headers).timeout(const Duration(seconds: 12));
    if (res.statusCode == 404) return null;
    if (res.statusCode != 200) throw Exception('Wikipedia HTTP ${res.statusCode}');
    final json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    if (json['type'] == 'disambiguation') return null;
    return WikiSummary.fromApi(json);
  }

  Future<String?> _searchTitle(String query) async {
    final uri = Uri.https(_host, '/w/api.php', {
      'action': 'query',
      'list': 'search',
      'srsearch': query,
      'srlimit': '1',
      'format': 'json',
      'origin': '*',
    });
    final res = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) return null;
    final json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final hits = (json['query']?['search'] as List?) ?? const [];
    return hits.isEmpty ? null : (hits.first as Map)['title'] as String;
  }
}
