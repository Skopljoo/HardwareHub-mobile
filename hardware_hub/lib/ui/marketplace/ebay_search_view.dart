import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../data/models/component.dart';
import '../../data/remote/ebay_service.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/wiki_card.dart';
import 'ebay_settings_screen.dart';

/// Pretraga stvarnih eBay ponuda (dostava u BiH) sa statistikom cijena u KM.
class EbaySearchView extends ConsumerStatefulWidget {
  const EbaySearchView({super.key, this.initialQuery = '', this.reference});

  final String initialQuery;

  /// Komponenta iz kataloga za poređenje sa cijenom novog dijela.
  final Component? reference;

  @override
  ConsumerState<EbaySearchView> createState() => _EbaySearchViewState();
}

class _EbaySearchViewState extends ConsumerState<EbaySearchView> {
  late final TextEditingController _controller = TextEditingController(text: widget.initialQuery);
  late String _query = widget.initialQuery;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => setState(() => _query = _controller.text.trim());

  @override
  Widget build(BuildContext context) {
    final configAsync = ref.watch(ebayConfigProvider);

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _submit(),
              decoration: appInputDecoration(hint: 'npr. RTX 3060, Ryzen 5 5600X…', icon: Icons.search),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: AppColors.accent,
              minimumSize: const Size(48, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.arrow_forward, color: Colors.white),
            onPressed: _submit,
          ),
        ]),
      ),
      Expanded(
        child: configAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => EmptyState(icon: Icons.error_outline, title: 'Greška', subtitle: '$e'),
          data: (config) {
            if (!config.isConfigured) return const _NotConfigured();
            if (_query.isEmpty) {
              return EmptyState(
                icon: Icons.travel_explore,
                title: 'Pretraži eBay',
                subtitle: 'Prikazuju se samo ponude sa ${ebayMarketplaces[config.marketplace]} '
                    'koje se šalju u Bosnu i Hercegovinu.',
              );
            }
            return _Results(query: _query, reference: widget.reference);
          },
        ),
      ),
    ]);
  }
}

class _NotConfigured extends StatelessWidget {
  const _NotConfigured();

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.key_outlined,
      title: 'Potrebni su eBay API ključevi',
      subtitle: 'Besplatan developer račun na developer.ebay.com → Application Keys → Production. '
          'Unesi Client ID i Client Secret u postavkama.',
      action: OutlinedButton.icon(
        icon: const Icon(Icons.settings),
        label: const Text('Otvori postavke'),
        onPressed: () =>
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EbaySettingsScreen())),
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({required this.query, this.reference});
  final String query;
  final Component? reference;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(ebaySearchProvider(query));
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => EmptyState(
        icon: Icons.cloud_off,
        title: 'eBay pretraga nije uspjela',
        subtitle: '$e',
        action: OutlinedButton(
          onPressed: () => ref.invalidate(ebaySearchProvider(query)),
          child: const Text('Pokušaj ponovo'),
        ),
      ),
      data: (r) {
        if (r.items.isEmpty) {
          return const EmptyState(
            icon: Icons.search_off,
            title: 'Nema ponuda sa dostavom u BiH',
            subtitle: 'Probaj kraći pojam ili promijeni tržište / stanje u postavkama.',
          );
        }
        return RefreshIndicator(
          onRefresh: () => ref.refresh(ebaySearchProvider(query).future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
            children: [
              EbayStatsCard(result: r, reference: reference),
              const SizedBox(height: 12),
              for (final item in r.items) EbayItemCard(item: item),
            ],
          ),
        );
      },
    );
  }
}

/// Sažetak tržišnih cijena (min / medijan / prosjek) u KM.
class EbayStatsCard extends StatelessWidget {
  const EbayStatsCard({super.key, required this.result, this.reference});
  final EbaySearchResult result;
  final Component? reference;

  @override
  Widget build(BuildContext context) {
    final r = result;
    Widget stat(String label, double? km) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: AppText.body(10, weight: FontWeight.w600, color: AppColors.textMuted)),
            const SizedBox(height: 2),
            Text(km == null ? '—' : Fmt.km(km, decimals: 0), style: AppText.mono(14, weight: FontWeight.w700)),
          ]),
        );

    final median = r.medianKm;
    final ref = reference;
    return AppCard(
      borderColor: AppColors.accent.withValues(alpha: 0.4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.insights, size: 18, color: AppColors.accentLight),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Tržište: "${r.query}"', style: AppText.body(13, weight: FontWeight.w600)),
          ),
          Text('${r.items.length} od ${r.total}', style: AppText.mono(11, color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: 4),
        Text(
          '${ebayMarketplaces[r.config.marketplace]} · ${r.config.condition.label} · dostava u BiH',
          style: AppText.body(11, color: AppColors.textMuted),
        ),
        const SizedBox(height: 12),
        Row(children: [
          stat('NAJNIŽA', r.minKm),
          stat('MEDIJAN', median),
          stat('PROSJEK', r.avgKm),
        ]),
        if (ref != null && median != null) ...[
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Text(
            'Nova cijena u katalogu: ${Fmt.km(ref.priceKm, decimals: 0)} · '
            'medijan na eBayu je ${_diff(median, ref.priceKm)}',
            style: AppText.body(12, color: AppColors.textSecondary),
          ),
        ],
      ]),
    );
  }

  static String _diff(double market, double catalog) {
    final pct = ((market / catalog - 1) * 100).round();
    return pct <= 0 ? '${-pct} % jeftiniji' : '$pct % skuplji';
  }
}

class EbayItemCard extends StatelessWidget {
  const EbayItemCard({super.key, required this.item});
  final EbayItem item;

  @override
  Widget build(BuildContext context) {
    final i = item;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      onTap: i.itemUrl.isEmpty ? null : () => openExternalUrl(context, i.itemUrl),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 84,
            height: 84,
            color: const Color(0xFFF2F3F5),
            child: i.imageUrl == null
                ? const Icon(Icons.image_outlined, color: AppColors.textMuted)
                : Image.network(
                    i.imageUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: AppColors.textMuted),
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(i.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body(13, weight: FontWeight.w600)),
            const SizedBox(height: 6),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(
                i.priceKm != null ? Fmt.km(i.priceKm!) : '${i.price.toStringAsFixed(2)} ${i.currency}',
                style: AppText.mono(14, weight: FontWeight.w700),
              ),
              const SizedBox(width: 8),
              if (i.currency == 'EUR')
                Text('€ ${Fmt.number(i.price)}', style: AppText.mono(11, color: AppColors.textSecondary)),
            ]),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (i.condition != null) SpecChip(i.condition!),
              if (i.isAuction) const SpecChip('Aukcija', color: AppColors.warning),
              if (i.country != null) SpecChip('📍 ${i.country}'),
              SpecChip(i.shippingKm == null
                  ? (i.shippingCost == null ? 'Dostava: ?' : 'Dostava: ${i.shippingCost} ${i.currency}')
                  : i.shippingKm == 0
                      ? 'Besplatna dostava'
                      : 'Dostava: ${Fmt.km(i.shippingKm!, decimals: 0)}'),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// Ekran eBay pretrage za jednu komponentu (otvara se iz detalja).
class EbaySearchScreen extends StatelessWidget {
  const EbaySearchScreen({super.key, required this.component});
  final Component component;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('eBay · ${component.searchQuery}', style: AppText.heading(17)),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EbaySettingsScreen())),
          ),
        ],
      ),
      body: EbaySearchView(initialQuery: component.searchQuery, reference: component),
    );
  }
}
