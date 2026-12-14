import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/component.dart';
import '../../domain/compatibility_service.dart';
import '../../state/providers.dart';
import '../catalog/component_detail_screen.dart';
import '../widgets/common.dart';

/// Ekran za odabir komponente za jedan slot, sa "Compatibility Filterom".
class PartPickerScreen extends ConsumerStatefulWidget {
  const PartPickerScreen({super.key, required this.category});
  final ComponentCategory category;

  @override
  ConsumerState<PartPickerScreen> createState() => _PartPickerScreenState();
}

class _PartPickerScreenState extends ConsumerState<PartPickerScreen> {
  bool _compatFilter = true; // ON po defaultu
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(componentsByCategoryProvider(widget.category));
    final build = ref.watch(currentBuildProvider);
    final service = ref.watch(compatibilityServiceProvider);
    final selected = build.parts[widget.category];

    return Scaffold(
      appBar: AppBar(
        title: Text('Odaberi: ${widget.category.label}', style: AppText.heading(17)),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(icon: Icons.error_outline, title: 'Greška', subtitle: '$e'),
        data: (all) {
          final q = _query.trim().toLowerCase();
          final matches = all
              .where((c) => q.isEmpty || '${c.name} ${c.brand} ${c.generation}'.toLowerCase().contains(q))
              .toList();

          // provjera svakog kandidata naspram ostatka builda
          final checked = [
            for (final c in matches) (c, service.issuesForCandidate(build.parts, c)),
          ];
          final incompatible = checked.where((e) => e.$2.any((i) => i.isError)).length;
          final visible = _compatFilter ? checked.where((e) => !e.$2.any((i) => i.isError)).toList() : checked;

          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: appInputDecoration(hint: 'Pretraži ${widget.category.label.toLowerCase()}…', icon: Icons.search),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: SwitchListTile(
                value: _compatFilter,
                onChanged: (v) => setState(() => _compatFilter = v),
                title: Text('Compatibility Filter', style: AppText.body(14, weight: FontWeight.w600)),
                subtitle: Text(
                  _compatFilter
                      ? 'Sakriveno nekompatibilnih: $incompatible'
                      : 'Nekompatibilni dijelovi su označeni crveno ($incompatible)',
                  style: AppText.body(12, color: AppColors.textSecondary),
                ),
              ),
            ),
            Expanded(
              child: visible.isEmpty
                  ? const EmptyState(
                      icon: Icons.filter_alt_off_outlined,
                      title: 'Nema kompatibilnih komponenti',
                      subtitle: 'Isključi Compatibility Filter ili promijeni ostale dijelove builda.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: visible.length,
                      itemBuilder: (context, i) {
                        final (c, issues) = visible[i];
                        final isError = issues.any((x) => x.isError);
                        return ComponentTile(
                          component: c,
                          issues: issues,
                          dimmed: isError,
                          selected: selected?.id == c.id,
                          onTap: () => _select(c, issues),
                          trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            PriceText(c.priceKm, size: 13),
                            const SizedBox(height: 4),
                            InkWell(
                              onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) => ComponentDetailScreen(component: c))),
                              child: Text('Detalji',
                                  style: AppText.body(12, weight: FontWeight.w600, color: AppColors.accentLight)),
                            ),
                          ]),
                        );
                      },
                    ),
            ),
          ]);
        },
      ),
    );
  }

  Future<void> _select(Component c, List<CompatibilityIssue> issues) async {
    if (issues.any((i) => i.isError)) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.card,
          title: const Text('Komponenta nije kompatibilna'),
          content: Text(issues.where((i) => i.isError).map((i) => '• ${i.message}').join('\n')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Odustani')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ipak dodaj')),
          ],
        ),
      );
      if (ok != true) return;
    }
    ref.read(currentBuildProvider.notifier).setPart(c);
    if (mounted) Navigator.of(context).pop();
  }
}
