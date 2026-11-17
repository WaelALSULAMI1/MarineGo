import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

typedef UrlOpener = Future<bool> Function(Uri url);

Future<bool> openExternalUrl(Uri url) async {
  try {
    return await launchUrl(url, mode: LaunchMode.externalApplication);
  } on Exception {
    return false;
  }
}

class MarinaLocationCard extends StatelessWidget {
  const MarinaLocationCard({
    super.key,
    required this.marinaName,
    required this.mapsUrl,
    this.openUrl = openExternalUrl,
  });

  final String marinaName;
  final String? mapsUrl;
  final UrlOpener openUrl;

  Future<void> _openMap(BuildContext context, Uri url) async {
    final messenger = ScaffoldMessenger.of(context);
    final failureMessage = AppLocalizations.of(context).mapOpenFailed;
    if (!await openUrl(url)) {
      messenger.showSnackBar(SnackBar(content: Text(failureMessage)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final url = mapsUrl == null ? null : Uri.tryParse(mapsUrl!);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.locationTitle, style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                const CircleAvatar(
                  backgroundColor: AppColors.background,
                  foregroundColor: AppColors.ocean,
                  child: Icon(Icons.anchor),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Text(marinaName, style: textTheme.titleSmall)),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (url == null)
              Text(
                l10n.locationLinkUnavailable,
                style: textTheme.bodySmall?.copyWith(color: AppColors.muted),
              )
            else
              OutlinedButton.icon(
                onPressed: () => _openMap(context, url),
                icon: const Icon(Icons.map_outlined),
                label: Text(l10n.openInGoogleMaps),
              ),
          ],
        ),
      ),
    );
  }
}
