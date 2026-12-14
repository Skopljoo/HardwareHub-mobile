import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../data/models/component.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';

enum _BuildSort { newest, priceAsc, priceDesc }

class MyBuildsScreen extends ConsumerStatefulWidget {
  const MyBuildsScreen({super.key});

  @override
  ConsumerState<MyBuildsScreen> createState() => _MyBuildsScreenState();
}

class _MyBuildsScreenState extends ConsumerState<MyBuildsScreen> {
  _BuildSort _sort = _BuildSort.newest;
  bool _compareMode = false;
  final Set<int> _selected = {};

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(savedBuildsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(_compareMode ? 'Odaberi 2 builda' : 'Moji buildovi',
            style: AppText.heading(20, weight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: _compareMode ? 'Zatvori poređenje' : 'Uporedi cijene',
            icon: Icon(_compareMode ? Icons.close : Icons.compare_arrows),
            onPressed: () => setState(() {
              _compareMode = !_compareMode;
              _selected.clear();
            }),
          ),
          PopupMenuButton<_BuildSort>(
            icon: const Icon(Icons.sort),
            color: AppColors.card,
            initialValue: _sort,
            onSelected: (s) => setState(() => _sort = s),
            itemBuilder: (_) => const [
              PopupMenuItem(value: _BuildSort.newest, child: Text('Najnovije')),
              PopupMenuItem(value: _BuildSort.priceAsc, child: Text('Cijena ↑')),
              PopupMenuItem(value: _BuildSort.priceDesc, child: Text('Cijena ↓')),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: _compareMode && _selected.length == 2
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.compare_arrows),
              label: const Text('Uporedi'),
              onPressed: () {
                final all = async.valueOrNull ?? const [];
                final pair = all.where((b) => _selected.contains(b.build.id)).toList();
                if (pair.length == 2) {
                  Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => BuildComparisonScreen(a: pair[0], b: pair[1])));
                }
              },
            )
          : null,
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(icon: Icons.error_outline, title: 'Greška', subtitle: '$e'),
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'Još nema sačuvanih buildova',
              subtitle: 'Sklopi konfiguraciju u Builderu i sačuvaj je ikonom diskete.',
              action: OutlinedButton(
                onPressed: () => ref.read(navIndexProvider.notifier).state = 0,
                child: const Text('Otvori Builder'),
              ),
            );
          }
          final sorted = [...list];
          switch (_sort) {
            case _BuildSort.newest:
              sorted.sort((a, b) => b.build.updatedAt.compareTo(a.build.updatedAt));
            case _BuildSort.priceAsc:
              sorted.sort((a, b) => a.currentPriceKm.compareTo(b.currentPriceKm));
            case _BuildSort.priceDesc:
              sorted.sort((a, b) => b.currentPriceKm.compareTo(a.currentPriceKm));
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: sorted.length,
            itemBuilder: (context, i) => _BuildCard(
              rb: sorted[i],
              compareMode: _compareMode,
              selected: _selected.contains(sorted[i].build.id),
              onToggle: () => setState(() {
                final id = sorted[i].build.id!;
                if (_selected.contains(id)) {
                  _selected.remove(id);
                } else if (_selected.length < 2) {
                  _selected.add(id);
                }
              }),
            ),
          );
        },
      ),
    );
  }
}

class _BuildCard extends ConsumerWidget {
  const _BuildCard({required this.rb, required this.compareMode, required this.selected, required this.onToggle});
  final ResolvedBuild rb;
  final bool compareMode;
  final bool selected;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = rb.build;
    final delta = rb.priceDelta;

    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      borderColor: selected ? AppColors.accent : null,
      onTap: compareMode ? onToggle : () => _load(context, ref),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (compareMode)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Icon(selected ? Icons.check_box : Icons.check_box_outline_blank,
                  color: selected ? AppColors.accentLight : AppColors.textSecondary),
            ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.name, style: AppText.heading(16)),
              const SizedBox(height: 2),
              Text('Ažurirano ${Fmt.date(b.updatedAt)} · ${rb.parts.length}/8 komponenti',
                  style: AppText.body(12, color: AppColors.textSecondary)),
            ]),
          ),
          compatibilityBadge(rb.report),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final cat in ComponentCategory.values)
            if (rb.parts[cat] != null) SpecChip('${cat.shortLabel}: ${_short(rb.parts[cat]!.name)}'),
        ]),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: PriceText(rb.currentPriceKm, size: 18, align: CrossAxisAlignment.start)),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('⚡ ${rb.report.totalTdp} W', style: AppText.mono(12, color: AppColors.textSecondary)),
            if (delta.abs() >= 0.01)
              Text(
                '${delta > 0 ? '+' : ''}${Fmt.km(delta)} od čuvanja',
                style: AppText.mono(11, color: delta > 0 ? AppColors.error : AppColors.accentLight),
              ),
          ]),
        ]),
        if (rb.missingParts > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('${rb.missingParts} komponenti više nije u katalogu.',
                style: AppText.body(12, color: AppColors.warning)),
          ),
        if (!compareMode) ...[
          const SizedBox(height: 8),
          const Divider(height: 1),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton.icon(
              onPressed: () => _delete(context, ref),
              icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.error),
              label: const Text('Obriši', style: TextStyle(color: AppColors.error)),
            ),
            TextButton.icon(
              onPressed: () => _load(context, ref),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Učitaj u Builder'),
            ),
          ]),
        ],
      ]),
    );
  }

  static String _short(String name) => name.length > 22 ? '${name.substring(0, 21)}…' : name;

  void _load(BuildContext context, WidgetRef ref) {
    ref.read(currentBuildProvider.notifier).load(rb);
    ref.read(navIndexProvider.notifier).state = 0;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Učitano: ${rb.build.name}')));
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text('Obrisati build?'),
        content: Text('"${rb.build.name}" će biti trajno obrisan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Odustani')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Obriši', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(buildRepoProvider).delete(rb.build.id!);
    ref.invalidate(savedBuildsProvider);
  }
}

/// Poređenje cijena dva builda, slot po slot.
class BuildComparisonScreen extends StatelessWidget {
  const BuildComparisonScreen({super.key, required this.a, required this.b});
  final ResolvedBuild a;
  final ResolvedBuild b;

  @override
  Widget build(BuildContext context) {
    final diff = b.currentPriceKm - a.currentPriceKm;
    return Scaffold(
      appBar: AppBar(title: Text('Poređenje', style: AppText.heading(18))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(children: [
            Expanded(child: _header(a)),
            const SizedBox(width: 10),
            Expanded(child: _header(b)),
          ]),
          const SizedBox(height: 14),
          for (final cat in ComponentCategory.values) _row(cat),
          const SizedBox(height: 8),
          AppCard(
            borderColor: AppColors.accent.withValues(alpha: 0.5),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Razlika u cijeni', style: AppText.body(12, color: AppColors.textSecondary)),
              const SizedBox(height: 4),
              Text(
                diff.abs() < 0.01
                    ? 'Buildovi imaju istu cijenu'
                    : '"${diff > 0 ? b.build.name : a.build.name}" je skuplji za ${Fmt.km(diff.abs())} (${Fmt.eur(diff.abs())})',
                style: AppText.body(14, weight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text('Potrošnja: ${a.report.totalTdp} W vs ${b.report.totalTdp} W',
                  style: AppText.mono(12, color: AppColors.textSecondary)),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _header(ResolvedBuild rb) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(rb.build.name, style: AppText.heading(14), maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 6),
          PriceText(rb.currentPriceKm, size: 15, align: CrossAxisAlignment.start),
          const SizedBox(height: 6),
          compatibilityBadge(rb.report),
        ]),
      );

  Widget _row(ComponentCategory cat) {
    final pa = a.parts[cat];
    final pb = b.parts[cat];
    final cheaperA = pa != null && pb != null && pa.priceKm < pb.priceKm;
    final cheaperB = pa != null && pb != null && pb.priceKm < pa.priceKm;

    Widget cell(Component? c, bool cheaper) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: cheaper ? AppColors.accent.withValues(alpha: 0.6) : AppColors.border),
            ),
            child: c == null
                ? Text('—', style: AppText.body(12, color: AppColors.textMuted))
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.name, style: AppText.body(12), maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text(Fmt.km(c.priceKm),
                        style: AppText.mono(12, color: cheaper ? AppColors.accentLight : AppColors.textPrimary)),
                  ]),
          ),
        );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionLabel(cat.label),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            cell(pa, cheaperA),
            const SizedBox(width: 10),
            cell(pb, cheaperB),
          ]),
        ),
      ]),
    );
  }
}
