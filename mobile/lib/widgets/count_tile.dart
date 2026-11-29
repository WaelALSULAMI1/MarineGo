import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A dashboard counter: icon, number and label, read out as one phrase by screen readers.
class CountTile extends StatelessWidget {
  const CountTile({super.key, required this.label, required this.count, required this.icon, required this.color});

  final String label;
  final int count;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      label: '$label: $count',
      excludeSemantics: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$count', style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
