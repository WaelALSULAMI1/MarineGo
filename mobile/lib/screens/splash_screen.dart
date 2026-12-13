import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The MarineGo mark on navy, shown while Firebase starts and a saved session is restored (see `startApp`).
/// On the web it follows the same layout in `web/index.html`, which is visible while the app downloads.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: AppColors.navy,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(dimension: 144, child: Icon(Icons.sailing, color: AppColors.cyan, size: 96)),
                Text(
                  'MarineGo',
                  style: TextStyle(color: Colors.white, fontSize: 28, height: 36 / 28, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            // Not shown: on the web it makes the browser fetch the Arabic font now, so the first screen does not start
            // with empty boxes instead of letters.
            Offstage(child: Text('مرحبًا')),
            Align(
              alignment: Alignment(0, 0.6),
              child: SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.cyan),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
