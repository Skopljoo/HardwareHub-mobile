import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../core/utils/spec_format.dart';
import '../../data/models/component.dart';
import '../../domain/compatibility_service.dart';

/// Kartica sa tamnom pozadinom i tankom granicom.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderColor,
    this.onTap,
    this.margin,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? borderColor;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Material(
        color: color ?? AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: borderColor ?? AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Mali "chip" za specifikacije – monospace.
class SpecChip extends StatelessWidget {
  const SpecChip(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.withValues(alpha: 0.25)),
      ),
      child: Text(text, style: AppText.mono(11, color: c)),
    );
  }
}

/// Bedž (npr. "Kompatibilno", "Nekompatibilno").
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.color, this.icon});
  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
        Text(label, style: AppText.body(11, weight: FontWeight.w600, color: color)),
      ]),
    );
  }
}

class CategoryIcon extends StatelessWidget {
  const CategoryIcon(this.category, {super.key, this.size = 40, this.active = false});
  final ComponentCategory category;
  final double size;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: active ? AppColors.accent.withValues(alpha: 0.16) : AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: active ? AppColors.accent.withValues(alpha: 0.5) : AppColors.border),
      ),
      child: Icon(category.icon, size: size * 0.5, color: active ? AppColors.accentLight : AppColors.textSecondary),
    );
  }
}

/// Cijena u KM (monospace) + EUR ispod.
class PriceText extends StatelessWidget {
  const PriceText(this.km, {super.key, this.size = 14, this.showEur = true, this.align = CrossAxisAlignment.end});
  final double km;
  final double size;
  final bool showEur;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: align,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(Fmt.km(km), style: AppText.mono(size, weight: FontWeight.w600)),
        if (showEur) Text(Fmt.eur(km), style: AppText.mono(size * 0.75, color: AppColors.textSecondary)),
      ],
    );
  }
}

/// Red u listi komponenti (katalog, odabir dijela).
class ComponentTile extends StatelessWidget {
  const ComponentTile({
    super.key,
    required this.component,
    this.onTap,
    this.trailing,
    this.issues = const [],
    this.dimmed = false,
    this.selected = false,
  });

  final Component component;
  final VoidCallback? onTap;
  final Widget? trailing;
  final List<CompatibilityIssue> issues;
  final bool dimmed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final hasError = issues.any((i) => i.isError);
    final hasWarning = !hasError && issues.isNotEmpty;
    final border = selected
        ? AppColors.accent
        : hasError
            ? AppColors.error.withValues(alpha: 0.5)
            : hasWarning
                ? AppColors.warning.withValues(alpha: 0.5)
                : null;

    return Opacity(
      opacity: dimmed ? 0.55 : 1,
      child: AppCard(
        margin: const EdgeInsets.only(bottom: 10),
        onTap: onTap,
        borderColor: border,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CategoryIcon(component.category, size: 38, active: selected),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(component.name, style: AppText.body(14, weight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text('${component.brand} · ${component.releaseYear}',
                          style: AppText.body(12, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                trailing ?? PriceText(component.priceKm, size: 13),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final s in keySpecs(component).where((s) => s.isNotEmpty)) SpecChip(s)],
            ),
            if (issues.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final i in issues)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(i.isError ? Icons.cancel : Icons.warning_amber_rounded,
                        size: 14, color: i.isError ? AppColors.error : AppColors.warning),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(i.message,
                          style: AppText.body(12, color: i.isError ? AppColors.error : AppColors.warning)),
                    ),
                  ]),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Prikaz prazne liste.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.subtitle, this.action});
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 48, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Text(title, style: AppText.heading(16), textAlign: TextAlign.center),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!, style: AppText.body(13, color: AppColors.textSecondary), textAlign: TextAlign.center),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ]),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(text.toUpperCase(),
            style: AppText.body(11, weight: FontWeight.w600, color: AppColors.textMuted)
                .copyWith(letterSpacing: 1.1)),
      );
}

/// Primarno dugme u maslinasto-zelenoj.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onPressed, this.icon});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.border,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: AppText.body(15, weight: FontWeight.w600),
        ),
        onPressed: onPressed,
        icon: Icon(icon ?? Icons.check, size: 20),
        label: Text(label),
      ),
    );
  }
}

/// Bedž sa ukupnim statusom kompatibilnosti.
Widget compatibilityBadge(CompatibilityReport r) {
  if (r.hasErrors) {
    return StatusBadge(label: 'Nekompatibilno', color: AppColors.error, icon: Icons.cancel);
  }
  if (r.hasWarnings) {
    return StatusBadge(label: 'Upozorenje', color: AppColors.warning, icon: Icons.warning_amber_rounded);
  }
  return StatusBadge(label: 'Kompatibilno', color: AppColors.accentLight, icon: Icons.check_circle);
}
