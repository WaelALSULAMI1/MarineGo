import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

abstract final class Breakpoints {
  static const double tablet = 600;
  static const double desktop = 900;

  /// From this width management screens show a side navigation instead of app bar actions.
  static const double wide = 1024;
  static const double maxContentWidth = 1200;
}

class CenteredContent extends StatelessWidget {
  const CenteredContent({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Breakpoints.maxContentWidth),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: child,
        ),
      ),
    );
  }
}
