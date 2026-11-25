import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A titled card used for the parts of a listing screen.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            child,
          ],
        ),
      ),
    );
  }
}

/// Stretched children with the standard gap between them.
class SpacedColumn extends StatelessWidget {
  const SpacedColumn({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const SizedBox(height: AppSpacing.md),
          child,
        ],
      ],
    );
  }
}

/// A card of "label — value" rows, each with an icon.
class FactList extends StatelessWidget {
  const FactList({super.key, required this.facts});

  final List<(IconData, String, String)> facts;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            for (final (icon, label, value) in facts)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Row(
                  children: [
                    Icon(icon, color: AppColors.ocean),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: Text(label)),
                    Flexible(child: Text(value, textAlign: TextAlign.end, style: textTheme.titleSmall)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
