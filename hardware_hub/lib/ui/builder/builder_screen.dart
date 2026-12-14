import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../core/utils/spec_format.dart';
import '../../data/models/component.dart';
import '../../domain/compatibility_service.dart';
import '../../state/providers.dart';
import '../catalog/component_detail_screen.dart';
import '../widgets/common.dart';
import 'part_picker_screen.dart';

class BuilderScreen extends ConsumerWidget {
  const BuilderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final build = ref.watch(currentBuildProvider);
    final report = ref.watch(compatibilityProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('HardwareHub', style: AppText.heading(20, weight: FontWeight.w700)),
          Text(build.loadedBuildName ?? 'Novi build',
              style: AppText.body(12, color: AppColors.textSecondary)),
        ]),
        actions: [
          IconButton(
            tooltip: 'Sačuvaj build',
            icon: const Icon(Icons.save_outlined),
            onPressed: build.isEmpty ? null : () => _showSaveDialog(context, ref),
          ),
          IconButton(
            tooltip: 'Očisti',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: build.isEmpty ? null : () => _confirmClear(context, ref),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Sticky sažetak – uvijek vidljiv iznad liste slotova.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: _SummaryCard(totalKm: build.totalPriceKm, report: report, partCount: build.parts.length),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                const SectionLabel('Komponente'),
                for (final cat in ComponentCategory.values)
                  _SlotTile(
                    category: cat,
                    component: build.parts[cat],
                    hasError: report.affects(cat, errorsOnly: true),
                    hasWarning: report.affects(cat),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text('Očistiti build?'),
        content: const Text('Sve odabrane komponente biće uklonjene iz trenutnog builda.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Odustani')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Očisti', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (ok == true) ref.read(currentBuildProvider.notifier).clear();
  }

  Future<void> _showSaveDialog(BuildContext context, WidgetRef ref) async {
    final build = ref.read(currentBuildProvider);
    final controller = TextEditingController(text: build.loadedBuildName ?? '');
    final canUpdate = build.loadedBuildId != null;

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text('Sačuvaj konfiguraciju'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: appInputDecoration(hint: 'npr. Gaming AM5 build', label: 'Naziv'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Odustani')),
          if (canUpdate) TextButton(onPressed: () => Navigator.pop(ctx, 'update'), child: const Text('Ažuriraj')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'new'),
            child: Text(canUpdate ? 'Sačuvaj kao novi' : 'Sačuvaj'),
          ),
        ],
      ),
    );
    if (result == null) return;
    final name = controller.text.trim().isEmpty
        ? 'Build ${Fmt.date(DateTime.now())}'
        : controller.text.trim();
    await ref.read(currentBuildProvider.notifier).save(name, asNew: result == 'new');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sačuvano: $name')));
    }
  }
}

// ---------------------------------------------------------------------------

class _SummaryCard extends StatefulWidget {
  const _SummaryCard({required this.totalKm, required this.report, required this.partCount});
  final double totalKm;
  final CompatibilityReport report;
  final int partCount;

  @override
  State<_SummaryCard> createState() => _SummaryCardState();
}

class _SummaryCardState extends State<_SummaryCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.report;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('UKUPNA CIJENA', style: AppText.body(10, weight: FontWeight.w600, color: AppColors.textMuted)),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(Fmt.km(widget.totalKm), style: AppText.mono(24, weight: FontWeight.w700)),
                  ),
                  Text(Fmt.eur(widget.totalKm), style: AppText.mono(12, color: AppColors.textSecondary)),
                ]),
              ),
              Container(width: 1, height: 56, color: AppColors.border),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('POTROŠNJA', style: AppText.body(10, weight: FontWeight.w600, color: AppColors.textMuted)),
                  const SizedBox(height: 4),
                  Row(children: [
                    const Icon(Icons.bolt, size: 20, color: AppColors.accentLight),
                    Text(Fmt.watts(r.totalTdp), style: AppText.mono(22, weight: FontWeight.w700)),
                  ]),
                  Text(
                    r.recommendedPsuW == 0 ? 'Preporučeno PSU: —' : 'Preporučeno PSU: ${r.recommendedPsuW} W',
                    style: AppText.mono(11, color: AppColors.textSecondary),
                  ),
                ]),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _banner(r),
        ],
      ),
    );
  }

  Widget _banner(CompatibilityReport r) {
    if (widget.partCount == 0) {
      return _bannerBox(
        color: AppColors.textSecondary,
        icon: Icons.info_outline,
        title: 'Počni odabirom komponenti',
        child: null,
      );
    }
    if (r.issues.isEmpty) {
      return _bannerBox(
        color: AppColors.accentLight,
        icon: Icons.check_circle,
        title: 'Sve komponente su kompatibilne',
        child: null,
      );
    }
    final color = r.hasErrors ? AppColors.error : AppColors.warning;
    final shown = _expanded ? r.issues : r.issues.take(2).toList();
    return _bannerBox(
      color: color,
      icon: r.hasErrors ? Icons.error_outline : Icons.warning_amber_rounded,
      title: r.hasErrors
          ? 'Pronađeno konflikata: ${r.errors.length}${r.hasWarnings ? ' · upozorenja: ${r.warnings.length}' : ''}'
          : 'Upozorenja: ${r.warnings.length}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final i in shown)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(i.title,
                  style: AppText.body(13,
                      weight: FontWeight.w600, color: i.isError ? AppColors.error : AppColors.warning)),
              const SizedBox(height: 2),
              Text(i.message, style: AppText.body(12, color: AppColors.textPrimary)),
            ]),
          ),
        if (r.issues.length > 2)
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_expanded ? 'Prikaži manje' : 'Prikaži sve (${r.issues.length})',
                  style: AppText.body(12, weight: FontWeight.w600, color: AppColors.textSecondary)),
            ),
          ),
      ]),
    );
  }

  Widget _bannerBox({required Color color, required IconData icon, required String title, Widget? child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: AppText.body(13, weight: FontWeight.w600, color: color))),
        ]),
        if (child != null) child,
      ]),
    );
  }
}

// ---------------------------------------------------------------------------

class _SlotTile extends ConsumerWidget {
  const _SlotTile({
    required this.category,
    required this.component,
    required this.hasError,
    required this.hasWarning,
  });

  final ComponentCategory category;
  final Component? component;
  final bool hasError;
  final bool hasWarning;

  void _openPicker(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PartPickerScreen(category: category)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = component;
    final border = hasError
        ? AppColors.error.withValues(alpha: 0.6)
        : hasWarning
            ? AppColors.warning.withValues(alpha: 0.6)
            : null;

    if (c == null) {
      return AppCard(
        margin: const EdgeInsets.only(bottom: 10),
        onTap: () => _openPicker(context),
        child: Row(children: [
          CategoryIcon(category),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(category.label, style: AppText.body(14, weight: FontWeight.w600)),
              Text('Nije odabrano', style: AppText.body(12, color: AppColors.textMuted)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.accent.withValues(alpha: 0.6)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.add, size: 16, color: AppColors.accentLight),
              const SizedBox(width: 4),
              Text('Dodaj', style: AppText.body(12, weight: FontWeight.w600, color: AppColors.accentLight)),
            ]),
          ),
        ]),
      );
    }

    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      borderColor: border,
      onTap: () => _openPicker(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CategoryIcon(category, active: !hasError),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(category.shortLabel.toUpperCase(),
                  style: AppText.body(10, weight: FontWeight.w600, color: AppColors.textMuted)),
              const SizedBox(height: 2),
              Text(c.name, style: AppText.body(14, weight: FontWeight.w600)),
            ]),
          ),
          PriceText(c.priceKm, size: 13),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final s in keySpecs(c).where((s) => s.isNotEmpty)) SpecChip(s),
            ]),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Detalji',
            icon: const Icon(Icons.info_outline, size: 20, color: AppColors.textSecondary),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => ComponentDetailScreen(component: c))),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Ukloni',
            icon: const Icon(Icons.close, size: 20, color: AppColors.textSecondary),
            onPressed: () => ref.read(currentBuildProvider.notifier).removePart(category),
          ),
        ]),
      ]),
    );
  }
}
