import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../core/utils/spec_format.dart';
import '../../data/models/component.dart';
import '../../state/providers.dart';
import '../marketplace/ebay_search_view.dart';
import '../widgets/common.dart';
import '../widgets/wiki_card.dart';

class ComponentDetailScreen extends ConsumerWidget {
  const ComponentDetailScreen({super.key, required this.component});
  final Component component;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = component;
    final build = ref.watch(currentBuildProvider);
    final service = ref.watch(compatibilityServiceProvider);
    final current = build.parts[c.category];
    final isInBuild = current?.id == c.id;
    final issues = service.issuesForCandidate(build.parts, c);
    final otherParts = build.parts.keys.where((k) => k != c.category).length;

    return Scaffold(
      appBar: AppBar(title: Text(c.category.label, style: AppText.heading(17))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          AppCard(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CategoryIcon(c.category, size: 48, active: true),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.brand.toUpperCase(),
                        style: AppText.body(11, weight: FontWeight.w600, color: AppColors.textMuted)),
                    const SizedBox(height: 2),
                    Text(c.name, style: AppText.heading(19)),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(child: PriceText(c.priceKm, size: 22, align: CrossAxisAlignment.start)),
                SpecChip(c.generation, color: AppColors.accentLight),
              ]),
              const SizedBox(height: 4),
              Text('Cijene su orijentacione maloprodajne cijene.',
                  style: AppText.body(11, color: AppColors.textMuted)),
            ]),
          ),
          const SizedBox(height: 16),
          const SectionLabel('O seriji (Wikipedia)'),
          WikiCard(title: c.wikiTitle),
          const SizedBox(height: 16),
          const SectionLabel('Polovno tržište (eBay, dostava u BiH)'),
          _EbayPreview(component: c),
          const SizedBox(height: 16),
          if (otherParts > 0) ...[
            const SectionLabel('Kompatibilnost sa trenutnim buildom'),
            AppCard(
              borderColor: issues.isEmpty
                  ? AppColors.accent.withValues(alpha: 0.5)
                  : issues.any((i) => i.isError)
                      ? AppColors.error.withValues(alpha: 0.5)
                      : AppColors.warning.withValues(alpha: 0.5),
              child: issues.isEmpty
                  ? Row(children: [
                      const Icon(Icons.check_circle, color: AppColors.accentLight, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('Kompatibilno sa odabranim komponentama.',
                            style: AppText.body(13, color: AppColors.accentLight)),
                      ),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final i in issues)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Icon(i.isError ? Icons.cancel : Icons.warning_amber_rounded,
                                size: 18, color: i.isError ? AppColors.error : AppColors.warning),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(i.title, style: AppText.body(13, weight: FontWeight.w600)),
                                Text(i.message, style: AppText.body(12, color: AppColors.textSecondary)),
                              ]),
                            ),
                          ]),
                        ),
                    ]),
            ),
            const SizedBox(height: 16),
          ],
          const SectionLabel('Tehničke specifikacije'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final (i, row) in specRows(c).indexed)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      flex: 5,
                      child: Text(row.$1, style: AppText.body(13, color: AppColors.textSecondary)),
                    ),
                    Expanded(
                      flex: 6,
                      child: Text(row.$2, textAlign: TextAlign.right, style: AppText.mono(13)),
                    ),
                  ]),
                ),
            ]),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: PrimaryButton(
            icon: isInBuild ? Icons.check : Icons.add_shopping_cart,
            label: isInBuild
                ? 'Već je u buildu'
                : current == null
                    ? 'Dodaj u trenutni Build'
                    : 'Zamijeni u buildu (${current.name})',
            onPressed: isInBuild
                ? null
                : () {
                    ref.read(currentBuildProvider.notifier).setPart(c);
                    final nav = ref.read(navIndexProvider.notifier);
                    final navigator = Navigator.of(context);
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('${c.name} dodan u build · ${Fmt.km(c.priceKm)}'),
                      action: SnackBarAction(
                        label: 'Idi na Builder',
                        onPressed: () {
                          nav.state = 0;
                          navigator.popUntil((r) => r.isFirst);
                        },
                      ),
                    ));
                  },
          ),
        ),
      ),
    );
  }
}

/// Kratki pregled eBay cijena + ulaz u punu pretragu.
class _EbayPreview extends ConsumerWidget {
  const _EbayPreview({required this.component});
  final Component component;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(ebayConfigProvider).valueOrNull;
    void open() => Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => EbaySearchScreen(component: component)));

    if (config == null || !config.isConfigured) {
      return AppCard(
        onTap: open,
        child: Row(children: [
          const Icon(Icons.storefront_outlined, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Text('Poveži eBay API da vidiš stvarne cijene polovnih "${component.searchQuery}".',
                style: AppText.body(13, color: AppColors.textSecondary)),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ]),
      );
    }

    final async = ref.watch(ebaySearchProvider(component.searchQuery));
    return async.when(
      loading: () => const AppCard(
        child: SizedBox(height: 60, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
      ),
      error: (e, _) => AppCard(
        onTap: open,
        child: Text('$e', style: AppText.body(12, color: AppColors.error)),
      ),
      data: (r) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (r.items.isEmpty)
          AppCard(child: Text('Trenutno nema ponuda sa dostavom u BiH.', style: AppText.body(13)))
        else
          EbayStatsCard(result: r, reference: component),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: open,
          icon: const Icon(Icons.list_alt),
          label: Text('Prikaži sve ponude (${r.items.length})'),
        ),
      ]),
    );
  }
}
