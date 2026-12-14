import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../data/models/component.dart';
import '../../data/models/listing.dart';
import '../../state/providers.dart';
import '../catalog/component_detail_screen.dart';
import '../widgets/common.dart';
import 'add_listing_screen.dart';
import 'ebay_search_view.dart';
import 'ebay_settings_screen.dart';

/// Oglasi: lokalni (SQLite) + stvarne ponude sa eBaya (API).
class MarketplaceScreen extends StatelessWidget {
  const MarketplaceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Oglasi', style: AppText.heading(20, weight: FontWeight.w700)),
          actions: [
            IconButton(
              tooltip: 'eBay postavke',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EbaySettingsScreen())),
            ),
            const SizedBox(width: 4),
          ],
          bottom: TabBar(
            indicatorColor: AppColors.accentLight,
            labelColor: AppColors.accentLight,
            unselectedLabelColor: AppColors.textSecondary,
            dividerColor: AppColors.border,
            labelStyle: AppText.body(13, weight: FontWeight.w600),
            tabs: const [
              Tab(icon: Icon(Icons.storefront_outlined, size: 20), text: 'Lokalni oglasi'),
              Tab(icon: Icon(Icons.public, size: 20), text: 'eBay (dostava u BiH)'),
            ],
          ),
        ),
        body: const TabBarView(children: [
          _LocalListingsTab(),
          EbaySearchView(),
        ]),
      ),
    );
  }
}

class _LocalListingsTab extends ConsumerStatefulWidget {
  const _LocalListingsTab();

  @override
  ConsumerState<_LocalListingsTab> createState() => _LocalListingsTabState();
}

class _LocalListingsTabState extends ConsumerState<_LocalListingsTab> {
  ComponentCategory? _category;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(listingsProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Novi oglas'),
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AddListingScreen())),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: appInputDecoration(hint: 'Pretraži oglase ili lokaciju…', icon: Icons.search),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _chip('Sve', _category == null, () => setState(() => _category = null)),
              for (final c in ComponentCategory.values)
                _chip(c.shortLabel, _category == c, () => setState(() => _category = c)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: async.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => EmptyState(icon: Icons.error_outline, title: 'Greška', subtitle: '$e'),
            data: (all) {
              final q = _query.trim().toLowerCase();
              final list = all
                  .where((l) => _category == null || l.category == _category)
                  .where((l) => q.isEmpty || '${l.title} ${l.location} ${l.description}'.toLowerCase().contains(q))
                  .toList();
              if (list.isEmpty) {
                return const EmptyState(
                  icon: Icons.storefront_outlined,
                  title: 'Nema oglasa',
                  subtitle: 'Dodaj prvi oglas za polovnu komponentu.',
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                itemCount: list.length,
                itemBuilder: (context, i) => _ListingCard(listing: list[i]),
              );
            },
          ),
        ),
      ]),
    );
  }

  Widget _chip(String label, bool active, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? AppColors.accent.withValues(alpha: 0.18) : AppColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: active ? AppColors.accent : AppColors.border),
            ),
            child: Text(label,
                style: AppText.body(13,
                    weight: FontWeight.w600, color: active ? AppColors.accentLight : AppColors.textSecondary)),
          ),
        ),
      );
}

Color _conditionColor(ListingCondition c) => switch (c) {
      ListingCondition.asNew => AppColors.accentLight,
      ListingCondition.used => AppColors.textSecondary,
      ListingCondition.worn => AppColors.warning,
      ListingCondition.faulty => AppColors.error,
    };

class _ListingCard extends ConsumerWidget {
  const _ListingCard({required this.listing});
  final Listing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = listing;
    final linked = l.componentId == null ? null : ref.watch(componentByIdProvider(l.componentId!)).valueOrNull;

    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      onTap: () => _showDetail(context, ref, linked),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CategoryIcon(l.category),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.title, style: AppText.body(14, weight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text('${l.location} · ${Fmt.date(l.createdAt)}',
                  style: AppText.body(12, color: AppColors.textSecondary)),
            ]),
          ),
          PriceText(l.priceKm, size: 14),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          StatusBadge(label: l.condition.label, color: _conditionColor(l.condition)),
          const Spacer(),
          if (linked != null && linked.priceKm > 0)
            Text(
              'Novo: ${Fmt.km(linked.priceKm, decimals: 0)} · ${_savings(l.priceKm, linked.priceKm)}',
              style: AppText.mono(11, color: AppColors.textSecondary),
            ),
        ]),
      ]),
    );
  }

  static String _savings(double used, double newPrice) {
    final pct = ((1 - used / newPrice) * 100).round();
    return pct >= 0 ? '−$pct %' : '+${-pct} %';
  }

  void _showDetail(BuildContext context, WidgetRef ref, Component? linked) {
    final l = listing;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.category.label.toUpperCase(),
                style: AppText.body(11, weight: FontWeight.w600, color: AppColors.textMuted)),
            const SizedBox(height: 4),
            Text(l.title, style: AppText.heading(19)),
            const SizedBox(height: 12),
            Row(children: [
              PriceText(l.priceKm, size: 20, align: CrossAxisAlignment.start),
              const Spacer(),
              StatusBadge(label: l.condition.label, color: _conditionColor(l.condition)),
            ]),
            const SizedBox(height: 16),
            _info(Icons.place_outlined, l.location),
            _info(Icons.phone_outlined, l.contact),
            _info(Icons.calendar_today_outlined, 'Objavljeno ${Fmt.date(l.createdAt)}'),
            if (l.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(l.description, style: AppText.body(14, color: AppColors.textSecondary)),
            ],
            if (linked != null) ...[
              const SizedBox(height: 16),
              AppCard(
                color: AppColors.background,
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => ComponentDetailScreen(component: linked)));
                },
                child: Row(children: [
                  CategoryIcon(linked.category, size: 34, active: true),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(linked.name, style: AppText.body(13, weight: FontWeight.w600)),
                      Text('Nova cijena u katalogu: ${Fmt.km(linked.priceKm)}',
                          style: AppText.mono(11, color: AppColors.textSecondary)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                ]),
              ),
            ],
            const SizedBox(height: 16),
            Row(children: [
              TextButton.icon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await ref.read(listingRepoProvider).delete(l.id!);
                  ref.invalidate(listingsProvider);
                },
                icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 18),
                label: const Text('Obriši oglas', style: TextStyle(color: AppColors.error)),
              ),
              const Spacer(),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Zatvori')),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _info(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppText.body(14))),
        ]),
      );
}
