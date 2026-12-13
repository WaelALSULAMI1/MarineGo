import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';

/// Tells the user when the server cannot be reached, with a retry, and shows nothing otherwise. The server's address is
/// only written to the console of a debug build.
class ConnectionStatusCard extends StatefulWidget {
  const ConnectionStatusCard({super.key, required this.apiClient});

  final ApiClient apiClient;

  @override
  State<ConnectionStatusCard> createState() => _ConnectionStatusCardState();
}

class _ConnectionStatusCardState extends State<ConnectionStatusCard> {
  bool _unavailable = false;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final status = await widget.apiClient.checkHealth();
    if (kDebugMode) {
      debugPrint('MarineGo API ${widget.apiClient.baseUrl}: ${status.name}');
    }
    if (mounted) {
      setState(() {
        _unavailable = status == ServerStatus.unavailable;
        _checking = false;
      });
    }
  }

  void _retry() {
    setState(() => _checking = true);
    _check();
  }

  @override
  Widget build(BuildContext context) {
    if (!_unavailable) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            if (_checking)
              const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
            else
              const Icon(Icons.cloud_off_outlined, color: AppColors.error),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                _checking ? l10n.serverChecking : l10n.serverUnavailable,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            if (!_checking)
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
