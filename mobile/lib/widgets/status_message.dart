import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class StatusMessage extends StatelessWidget {
  const StatusMessage({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  }) : isLoading = false;

  const StatusMessage.loading({super.key, required String message})
      : icon = null,
        title = message,
        message = null,
        actionLabel = null,
        onAction = null,
        isLoading = true;

  final IconData? icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
      child: Column(
        children: [
          if (isLoading)
            const CircularProgressIndicator()
          else
            Icon(icon, size: 48, color: AppColors.muted),
          const SizedBox(height: AppSpacing.md),
          Text(title, textAlign: TextAlign.center, style: textTheme.titleMedium),
          if (message != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
            ),
          ],
          if (actionLabel != null) ...[
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
