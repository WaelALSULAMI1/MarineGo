import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Tooltip(
      message: l10n.switchLanguageTooltip,
      child: TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(foregroundColor: Colors.white),
        icon: const Icon(Icons.language),
        label: Text(l10n.switchLanguage),
      ),
    );
  }
}
