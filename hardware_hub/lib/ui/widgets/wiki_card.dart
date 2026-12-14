import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../state/providers.dart';
import 'common.dart';

Future<void> openExternalUrl(BuildContext context, String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link se ne može otvoriti')));
  }
}

/// Kartica sa slikom i opisom iz Wikipedije (uživo preko REST API-ja).
class WikiCard extends ConsumerStatefulWidget {
  const WikiCard({super.key, required this.title});
  final String title;

  @override
  ConsumerState<WikiCard> createState() => _WikiCardState();
}

class _WikiCardState extends ConsumerState<WikiCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(wikiSummaryProvider(widget.title));

    return AppCard(
      padding: EdgeInsets.zero,
      child: async.when(
        loading: () => const SizedBox(
          height: 120,
          child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
        ),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            const Icon(Icons.cloud_off, size: 18, color: AppColors.textMuted),
            const SizedBox(width: 10),
            Expanded(
              child: Text('Wikipedia trenutno nije dostupna (provjeri internet).',
                  style: AppText.body(12, color: AppColors.textSecondary)),
            ),
            TextButton(
              onPressed: () => ref.invalidate(wikiSummaryProvider(widget.title)),
              child: const Text('Ponovo'),
            ),
          ]),
        ),
        data: (w) {
          if (w == null) {
            return Padding(
              padding: const EdgeInsets.all(14),
              child: Text('Nema članka na Wikipediji.', style: AppText.body(12, color: AppColors.textSecondary)),
            );
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (w.imageUrl != null)
              Container(
                width: double.infinity,
                height: 180,
                color: const Color(0xFFF2F3F5),
                padding: const EdgeInsets.all(8),
                child: Image.network(
                  w.imageUrl!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) =>
                      const Center(child: Icon(Icons.image_not_supported_outlined, color: AppColors.textMuted)),
                  loadingBuilder: (_, child, progress) => progress == null
                      ? child
                      : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(w.title, style: AppText.heading(15)),
                const SizedBox(height: 6),
                Text(
                  w.extract,
                  maxLines: _expanded ? null : 4,
                  overflow: _expanded ? null : TextOverflow.ellipsis,
                  style: AppText.body(13, color: AppColors.textSecondary).copyWith(height: 1.45),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  GestureDetector(
                    onTap: () => setState(() => _expanded = !_expanded),
                    child: Text(_expanded ? 'Manje' : 'Više',
                        style: AppText.body(12, weight: FontWeight.w600, color: AppColors.accentLight)),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: () => openExternalUrl(context, w.pageUrl),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('Wikipedia · CC BY-SA', style: AppText.body(11, color: AppColors.textMuted)),
                      const SizedBox(width: 4),
                      const Icon(Icons.open_in_new, size: 13, color: AppColors.textMuted),
                    ]),
                  ),
                ]),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}
