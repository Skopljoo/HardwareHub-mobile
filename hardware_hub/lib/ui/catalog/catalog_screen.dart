import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../data/models/component.dart';
import '../../data/repositories/component_repository.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import 'component_detail_screen.dart';

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _update(CatalogFilter Function(CatalogFilter f) fn) =>
      ref.read(catalogFilterProvider.notifier).update(fn);

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(catalogFilterProvider);
    final results = ref.watch(catalogResultsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('Katalog', style: AppText.heading(20, weight: FontWeight.w700)),
        actions: [
          PopupMenuButton<ComponentSort>(
            tooltip: 'Sortiranje',
            icon: const Icon(Icons.sort),
            color: AppColors.card,
            initialValue: filter.sort,
            onSelected: (s) => _update((f) => f.copyWith(sort: s)),
            itemBuilder: (_) => [
              for (final s in ComponentSort.values) PopupMenuItem(value: s, child: Text(s.label)),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _search,
                onChanged: (v) => _update((f) => f.copyWith(query: v)),
                decoration: appInputDecoration(hint: 'Pretraga po nazivu, brendu, generaciji…', icon: Icons.search),
              ),
            ),
            const SizedBox(width: 8),
            Badge(
              isLabelVisible: filter.activeFilterCount > 0,
              backgroundColor: AppColors.accent,
              label: Text('${filter.activeFilterCount}'),
              child: IconButton.outlined(
                style: IconButton.styleFrom(
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.tune),
                onPressed: () => _openFilters(context),
              ),
            ),
          ]),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _catChip('Sve', filter.category == null,
                  () => _update((f) => f.copyWith(clearCategory: true, brands: {}))),
              for (final c in ComponentCategory.values)
                _catChip(c.shortLabel, filter.category == c,
                    () => _update((f) => f.copyWith(category: c, brands: {}))),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: results.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => EmptyState(icon: Icons.error_outline, title: 'Greška', subtitle: '$e'),
            data: (list) => list.isEmpty
                ? const EmptyState(
                    icon: Icons.search_off,
                    title: 'Nema rezultata',
                    subtitle: 'Probaj drugi pojam ili ukloni filtere.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: list.length + 1,
                    itemBuilder: (context, i) {
                      if (i == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text('${list.length} komponenti',
                              style: AppText.body(12, color: AppColors.textSecondary)),
                        );
                      }
                      final c = list[i - 1];
                      return ComponentTile(
                        component: c,
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => ComponentDetailScreen(component: c))),
                      );
                    },
                  ),
          ),
        ),
      ]),
    );
  }

  Widget _catChip(String label, bool active, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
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

  void _openFilters(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => const _FilterSheet(),
    );
  }
}

class _FilterSheet extends ConsumerWidget {
  const _FilterSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(catalogFilterProvider);
    final brands = ref.watch(brandsProvider(f.category));
    void update(CatalogFilter Function(CatalogFilter) fn) => ref.read(catalogFilterProvider.notifier).update(fn);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppColors.borderStrong, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: Text('Filteri', style: AppText.heading(18))),
              TextButton(
                onPressed: () => update((x) => x.copyWith(
                      brands: {},
                      minPrice: CatalogFilter.minPriceBound,
                      maxPrice: CatalogFilter.maxPriceBound,
                      minYear: CatalogFilter.minYearBound,
                      maxYear: CatalogFilter.maxYearBound,
                    )),
                child: const Text('Resetuj'),
              ),
            ]),
            const SizedBox(height: 8),
            const SectionLabel('Brend'),
            brands.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('$e'),
              data: (list) => Wrap(spacing: 8, runSpacing: 8, children: [
                for (final b in list)
                  FilterChip(
                    label: Text(b),
                    selected: f.brands.contains(b),
                    showCheckmark: false,
                    selectedColor: AppColors.accent.withValues(alpha: 0.25),
                    backgroundColor: AppColors.background,
                    side: BorderSide(color: f.brands.contains(b) ? AppColors.accent : AppColors.border),
                    labelStyle: AppText.body(12,
                        color: f.brands.contains(b) ? AppColors.accentLight : AppColors.textSecondary),
                    onSelected: (sel) => update((x) {
                      final next = {...x.brands};
                      sel ? next.add(b) : next.remove(b);
                      return x.copyWith(brands: next);
                    }),
                  ),
              ]),
            ),
            const SizedBox(height: 20),
            const SectionLabel('Raspon cijena (KM)'),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(Fmt.km(f.minPrice, decimals: 0), style: AppText.mono(12)),
              Text(
                f.maxPrice >= CatalogFilter.maxPriceBound
                    ? '${Fmt.km(f.maxPrice, decimals: 0)}+'
                    : Fmt.km(f.maxPrice, decimals: 0),
                style: AppText.mono(12),
              ),
            ]),
            RangeSlider(
              values: RangeValues(f.minPrice, f.maxPrice),
              min: CatalogFilter.minPriceBound,
              max: CatalogFilter.maxPriceBound,
              divisions: 100,
              onChanged: (v) => update((x) => x.copyWith(minPrice: v.start, maxPrice: v.end)),
            ),
            const SizedBox(height: 12),
            const SectionLabel('Godina izlaska / generacija'),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('${f.minYear}', style: AppText.mono(12)),
              Text('${f.maxYear}', style: AppText.mono(12)),
            ]),
            RangeSlider(
              values: RangeValues(f.minYear.toDouble(), f.maxYear.toDouble()),
              min: CatalogFilter.minYearBound.toDouble(),
              max: CatalogFilter.maxYearBound.toDouble(),
              divisions: CatalogFilter.maxYearBound - CatalogFilter.minYearBound,
              onChanged: (v) => update((x) => x.copyWith(minYear: v.start.round(), maxYear: v.end.round())),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: PrimaryButton(label: 'Prikaži rezultate', onPressed: () => Navigator.pop(context)),
            ),
          ]),
        ),
      ),
    );
  }
}
