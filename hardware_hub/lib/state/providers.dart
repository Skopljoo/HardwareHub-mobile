import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../data/models/component.dart';
import '../data/models/listing.dart';
import '../data/models/saved_build.dart';
import '../data/remote/ebay_service.dart';
import '../data/remote/wikipedia_service.dart';
import '../data/repositories/build_repository.dart';
import '../data/repositories/component_repository.dart';
import '../data/repositories/listing_repository.dart';
import '../domain/compatibility_service.dart';

// ---------------------------------------------------------------------------
// Infrastruktura
// ---------------------------------------------------------------------------

/// Prepisuje se u main.dart nakon otvaranja baze.
final databaseProvider = Provider<AppDatabase>((ref) => throw UnimplementedError('databaseProvider'));

final componentRepoProvider = Provider((ref) => ComponentRepository(ref.watch(databaseProvider)));
final buildRepoProvider = Provider((ref) => BuildRepository(ref.watch(databaseProvider)));
final listingRepoProvider = Provider((ref) => ListingRepository(ref.watch(databaseProvider)));
final compatibilityServiceProvider = Provider((ref) => const CompatibilityService());

/// Aktivni tab u BottomNavigationBar-u.
final navIndexProvider = StateProvider<int>((ref) => 0);

// ---------------------------------------------------------------------------
// Trenutni build
// ---------------------------------------------------------------------------

class BuildState {
  const BuildState({this.parts = const {}, this.loadedBuildId, this.loadedBuildName});

  final Map<ComponentCategory, Component> parts;
  final int? loadedBuildId;
  final String? loadedBuildName;

  double get totalPriceKm => parts.values.fold(0.0, (s, c) => s + c.priceKm);
  bool get isEmpty => parts.isEmpty;

  BuildState copyWith({
    Map<ComponentCategory, Component>? parts,
    int? loadedBuildId,
    String? loadedBuildName,
    bool clearLoaded = false,
  }) =>
      BuildState(
        parts: parts ?? this.parts,
        loadedBuildId: clearLoaded ? null : (loadedBuildId ?? this.loadedBuildId),
        loadedBuildName: clearLoaded ? null : (loadedBuildName ?? this.loadedBuildName),
      );
}

class CurrentBuildNotifier extends Notifier<BuildState> {
  @override
  BuildState build() {
    Future.microtask(_restoreDraft);
    return const BuildState();
  }

  BuildRepository get _repo => ref.read(buildRepoProvider);

  Future<void> _restoreDraft() async {
    final draft = await _repo.loadDraft();
    if (draft == null || draft.parts.isEmpty) return;
    final comps = await ref.read(componentRepoProvider).byIds(draft.parts.values);
    final parts = <ComponentCategory, Component>{
      for (final e in draft.parts.entries)
        if (comps[e.value] != null) e.key: comps[e.value]!,
    };
    // ne prepisuj ako je korisnik već nešto izabrao u međuvremenu
    if (state.isEmpty) {
      state = BuildState(parts: parts, loadedBuildId: draft.buildId, loadedBuildName: draft.buildName);
    }
  }

  void _persist() {
    _repo.saveDraft(
      {for (final e in state.parts.entries) e.key: e.value.id},
      buildId: state.loadedBuildId,
      buildName: state.loadedBuildName,
    );
  }

  void setPart(Component c) {
    state = state.copyWith(parts: {...state.parts, c.category: c});
    _persist();
  }

  void removePart(ComponentCategory category) {
    state = state.copyWith(parts: Map.of(state.parts)..remove(category));
    _persist();
  }

  void clear() {
    state = const BuildState();
    _persist();
  }

  /// Učitava sačuvani build u Builder.
  void load(ResolvedBuild rb) {
    state = BuildState(parts: rb.parts, loadedBuildId: rb.build.id, loadedBuildName: rb.build.name);
    _persist();
  }

  /// Čuva build. Ako je [asNew] false i build je ranije učitan, ažurira postojeći.
  Future<void> save(String name, {bool asNew = true}) async {
    final now = DateTime.now();
    final ids = {for (final e in state.parts.entries) e.key: e.value.id};
    final existingId = state.loadedBuildId;
    if (!asNew && existingId != null) {
      final all = await _repo.all();
      final old = all.where((b) => b.id == existingId).firstOrNull;
      await _repo.update(SavedBuild(
        id: existingId,
        name: name,
        createdAt: old?.createdAt ?? now,
        updatedAt: now,
        partIds: ids,
        priceAtSave: state.totalPriceKm,
      ));
      state = state.copyWith(loadedBuildName: name);
    } else {
      final id = await _repo.insert(SavedBuild(
        name: name,
        createdAt: now,
        updatedAt: now,
        partIds: ids,
        priceAtSave: state.totalPriceKm,
      ));
      state = state.copyWith(loadedBuildId: id, loadedBuildName: name);
    }
    _persist();
    ref.invalidate(savedBuildsProvider);
  }
}

final currentBuildProvider = NotifierProvider<CurrentBuildNotifier, BuildState>(CurrentBuildNotifier.new);

final compatibilityProvider = Provider<CompatibilityReport>((ref) {
  final parts = ref.watch(currentBuildProvider.select((s) => s.parts));
  return ref.watch(compatibilityServiceProvider).check(parts);
});

// ---------------------------------------------------------------------------
// Katalog
// ---------------------------------------------------------------------------

/// Sve komponente jedne kategorije (za ekran odabira dijela).
final componentsByCategoryProvider =
    FutureProvider.family<List<Component>, ComponentCategory>((ref, category) {
  return ref.watch(componentRepoProvider).byCategory(category);
});

class CatalogFilter {
  const CatalogFilter({
    this.category,
    this.query = '',
    this.brands = const {},
    this.minPrice = minPriceBound,
    this.maxPrice = maxPriceBound,
    this.minYear = minYearBound,
    this.maxYear = maxYearBound,
    this.sort = ComponentSort.priceAsc,
  });

  static const double minPriceBound = 0;
  static const double maxPriceBound = 5000;
  static const int minYearBound = 2016;
  static const int maxYearBound = 2026;

  final ComponentCategory? category;
  final String query;
  final Set<String> brands;
  final double minPrice;
  final double maxPrice;
  final int minYear;
  final int maxYear;
  final ComponentSort sort;

  int get activeFilterCount =>
      (brands.isNotEmpty ? 1 : 0) +
      (minPrice > minPriceBound || maxPrice < maxPriceBound ? 1 : 0) +
      (minYear > minYearBound || maxYear < maxYearBound ? 1 : 0);

  CatalogFilter copyWith({
    ComponentCategory? category,
    bool clearCategory = false,
    String? query,
    Set<String>? brands,
    double? minPrice,
    double? maxPrice,
    int? minYear,
    int? maxYear,
    ComponentSort? sort,
  }) =>
      CatalogFilter(
        category: clearCategory ? null : (category ?? this.category),
        query: query ?? this.query,
        brands: brands ?? this.brands,
        minPrice: minPrice ?? this.minPrice,
        maxPrice: maxPrice ?? this.maxPrice,
        minYear: minYear ?? this.minYear,
        maxYear: maxYear ?? this.maxYear,
        sort: sort ?? this.sort,
      );
}

final catalogFilterProvider = StateProvider<CatalogFilter>((ref) => const CatalogFilter());

final catalogResultsProvider = FutureProvider<List<Component>>((ref) {
  final f = ref.watch(catalogFilterProvider);
  return ref.watch(componentRepoProvider).search(
        category: f.category,
        query: f.query,
        brands: f.brands,
        minPrice: f.minPrice > CatalogFilter.minPriceBound ? f.minPrice : null,
        maxPrice: f.maxPrice < CatalogFilter.maxPriceBound ? f.maxPrice : null,
        minYear: f.minYear > CatalogFilter.minYearBound ? f.minYear : null,
        maxYear: f.maxYear < CatalogFilter.maxYearBound ? f.maxYear : null,
        sort: f.sort,
      );
});

final brandsProvider = FutureProvider.family<List<String>, ComponentCategory?>((ref, category) {
  return ref.watch(componentRepoProvider).brands(category: category);
});

final componentByIdProvider = FutureProvider.family<Component?, String>((ref, id) {
  return ref.watch(componentRepoProvider).byId(id);
});

// ---------------------------------------------------------------------------
// Sačuvane konfiguracije
// ---------------------------------------------------------------------------

class ResolvedBuild {
  const ResolvedBuild({required this.build, required this.parts, required this.report});

  final SavedBuild build;
  final Map<ComponentCategory, Component> parts;
  final CompatibilityReport report;

  double get currentPriceKm => parts.values.fold(0.0, (s, c) => s + c.priceKm);
  double get priceDelta => currentPriceKm - build.priceAtSave;

  /// Broj dijelova koji više ne postoje u katalogu.
  int get missingParts => build.partIds.length - parts.length;
}

final savedBuildsProvider = FutureProvider<List<ResolvedBuild>>((ref) async {
  final builds = await ref.watch(buildRepoProvider).all();
  final allIds = builds.expand((b) => b.partIds.values);
  final comps = await ref.watch(componentRepoProvider).byIds(allIds);
  final service = ref.watch(compatibilityServiceProvider);
  return [
    for (final b in builds)
      () {
        final parts = <ComponentCategory, Component>{
          for (final e in b.partIds.entries)
            if (comps[e.value] != null) e.key: comps[e.value]!,
        };
        return ResolvedBuild(build: b, parts: parts, report: service.check(parts));
      }(),
  ];
});

// ---------------------------------------------------------------------------
// Marketplace
// ---------------------------------------------------------------------------

final listingsProvider = FutureProvider<List<Listing>>((ref) => ref.watch(listingRepoProvider).all());

// ---------------------------------------------------------------------------
// Vanjski API-ji: Wikipedia i eBay
// ---------------------------------------------------------------------------

final wikipediaServiceProvider = Provider((ref) => WikipediaService(ref.watch(databaseProvider)));
final ebayServiceProvider = Provider((ref) => EbayService(ref.watch(databaseProvider)));

/// Sažetak Wikipedia članka (slika + opis) po naslovu.
final wikiSummaryProvider = FutureProvider.family<WikiSummary?, String>((ref, title) {
  return ref.watch(wikipediaServiceProvider).summary(title);
});

final ebayConfigProvider = FutureProvider<EbayConfig>((ref) => ref.watch(ebayServiceProvider).loadConfig());

/// eBay pretraga (automatski se osvježava kad se promijene postavke).
final ebaySearchProvider = FutureProvider.autoDispose.family<EbaySearchResult, String>((ref, query) async {
  final config = await ref.watch(ebayConfigProvider.future);
  return ref.watch(ebayServiceProvider).search(query, config: config);
});
