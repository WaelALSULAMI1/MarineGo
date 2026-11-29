import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'centered_content.dart';

/// The building blocks shared by the administration screens: page width, surfaces, section headings,
/// status pills, metrics and progress. They only use colours and sizes from the app theme.

/// Centres the page and keeps it to a comfortable reading width, with side padding that grows with the screen.
class AdminContent extends StatelessWidget {
  const AdminContent({super.key, required this.child});

  final Widget child;

  static double gutterFor(double width) => width >= Breakpoints.desktop
      ? AppSpacing.xl
      : width >= Breakpoints.tablet
          ? AppSpacing.lg
          : AppSpacing.md;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Breakpoints.maxContentWidth),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: gutterFor(constraints.maxWidth)),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ),
    );
  }
}

/// A white card with the standard border, radius and padding. [accent] draws a coloured border for the
/// section that needs attention first.
class AdminSurface extends StatelessWidget {
  const AdminSurface({super.key, required this.child, this.padding, this.accent, this.color});

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? accent;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    // A semantics container, so screen readers can move between sections.
    return Semantics(
      container: true,
      child: _surface(),
    );
  }

  Widget _surface() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: accent ?? AppColors.outline, width: accent == null ? 1 : 1.5),
        boxShadow: const [BoxShadow(color: Color(0x0A0A1628), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Padding(padding: padding ?? const EdgeInsets.all(AppSpacing.lg - 4), child: child),
    );
  }
}

/// A section title with an optional one-line explanation and a widget at the end, such as a count.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.subtitle, this.icon, this.trailing});

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, color: AppColors.teal, size: 22)),
          const SizedBox(width: AppSpacing.sm),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: AppSpacing.sm), trailing!],
      ],
    );
  }
}

/// A readable status label: icon, text and a tinted background, so the state never depends on colour alone.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.icon, required this.color});

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A slim progress bar. Drawn by hand so it is never mistaken for a loading indicator.
class ProgressTrack extends StatelessWidget {
  const ProgressTrack({super.key, required this.value, this.color = AppColors.success, this.height = 6});

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: DecoratedBox(
          decoration: const BoxDecoration(color: AppColors.outline),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: value.clamp(0, 1),
              heightFactor: 1,
              child: ColoredBox(color: color),
            ),
          ),
        ),
      ),
    );
  }
}

/// One overview number with what it means. Tapping it can filter the related list.
class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.label,
    required this.count,
    required this.icon,
    required this.color,
    this.caption,
    this.onTap,
    this.compact = false,
    this.selected = false,
  });

  final String label;
  final int count;
  final IconData icon;
  final Color color;
  final String? caption;
  final VoidCallback? onTap;

  /// Icon beside the text instead of above it, for single-column phone layouts.
  final bool compact;

  /// Marks the card whose filter the queue currently shows.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final badge = DecoratedBox(
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
      child: SizedBox.square(dimension: 44, child: Icon(icon, color: color)),
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$count',
          style: textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink, height: 1.1),
        ),
        const SizedBox(height: 2),
        Text(label, style: textTheme.titleMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600)),
        if (caption != null) ...[
          const SizedBox(height: 2),
          Text(caption!, style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
        ],
      ],
    );
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: '$label: $count',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.tealSoft : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: selected ? AppColors.teal : AppColors.outline, width: selected ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: AppColors.tealSoft.withValues(alpha: 0.5),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md + 2),
            child: compact
                ? Row(children: [badge, const SizedBox(width: AppSpacing.md), Expanded(child: text)])
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [badge, const SizedBox(height: AppSpacing.md), text],
                  ),
          ),
        ),
      ),
    );
  }
}

/// A grey placeholder shown where a number or line of text is still loading.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, required this.height, this.color});

  final double? width;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color ?? AppColors.outline,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
    );
  }
}

/// A short contextual note, for example what the automatic document checks do and do not mean.
class InfoNote extends StatelessWidget {
  const InfoNote({
    super.key,
    required this.message,
    this.icon = Icons.info_outline,
    this.color = AppColors.teal,
    this.background = AppColors.tealSoft,
  });

  final String message;
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md - 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(message, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.ink)),
            ),
          ],
        ),
      ),
    );
  }
}

/// A pill-shaped filter option with a clear selected state. Built on [ChoiceChip] for keyboard and
/// screen reader support.
class FilterPill extends StatelessWidget {
  const FilterPill({super.key, required this.label, required this.selected, required this.onSelected, this.icon});

  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colors.white : AppColors.ink;
    return ChoiceChip(
      label: Text(label),
      avatar: icon == null ? null : Icon(icon, size: 18, color: foreground),
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: false,
      selectedColor: AppColors.navy,
      backgroundColor: Colors.white,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.navy : AppColors.outline)),
      labelStyle: Theme.of(context).textTheme.titleSmall?.copyWith(color: foreground, fontWeight: FontWeight.w600),
    );
  }
}
