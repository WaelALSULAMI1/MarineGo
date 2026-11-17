import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';

class ConnectionStatusCard extends StatefulWidget {
  const ConnectionStatusCard({super.key, required this.apiClient});

  final ApiClient apiClient;

  @override
  State<ConnectionStatusCard> createState() => _ConnectionStatusCardState();
}

class _ConnectionStatusCardState extends State<ConnectionStatusCard> {
  ServerStatus? _status;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final status = await widget.apiClient.checkHealth();
    if (mounted) {
      setState(() => _status = status);
    }
  }

  void _retry() {
    setState(() => _status = null);
    _check();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;

    final (Widget leading, String title, String? hint) = switch (_status) {
      null => (
          const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          l10n.serverChecking,
          null,
        ),
      ServerStatus.connected => (
          const Icon(Icons.cloud_done_outlined, color: AppColors.mint),
          l10n.serverConnected,
          null,
        ),
      ServerStatus.unavailable => (
          const Icon(Icons.cloud_off_outlined, color: AppColors.error),
          l10n.serverUnavailable,
          l10n.serverUnavailableHint,
        ),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            leading,
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: textTheme.titleSmall),
                  Text(
                    hint ?? widget.apiClient.baseUrl,
                    style: textTheme.bodySmall?.copyWith(color: AppColors.muted),
                  ),
                ],
              ),
            ),
            if (_status == ServerStatus.unavailable)
              TextButton.icon(
                onPressed: _retry,
                icon: const Icon(Icons.refresh),
                label: Text(l10n.retry),
              ),
          ],
        ),
      ),
    );
  }
}
