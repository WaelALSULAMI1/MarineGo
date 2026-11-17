import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

class TripImage extends StatelessWidget {
  const TripImage({super.key, required this.assetPath});

  final String? assetPath;

  @override
  Widget build(BuildContext context) {
    final path = assetPath;
    if (path == null) {
      return const TripImagePlaceholder();
    }
    return Image.asset(
      path,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stackTrace) => const TripImagePlaceholder(),
    );
  }
}

class TripImagePlaceholder extends StatelessWidget {
  const TripImagePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppLocalizations.of(context).imageUnavailable,
      image: true,
      child: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.cyan, AppColors.navyLight],
          ),
        ),
        child: Center(
          child: Icon(Icons.sailing, size: 56, color: Colors.white70),
        ),
      ),
    );
  }
}
