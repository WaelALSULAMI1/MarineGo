import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'screens/splash_screen.dart';
import 'services/api_client.dart';
import 'services/auth_controller.dart';
import 'services/auth_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  startApp(apiClient: ApiClient(baseUrl: apiBaseUrl), setUpAuth: setUpFirebaseAuth);
}

/// Shows the splash screen until Firebase has started and a saved session is restored, then the app. Neither can hold
/// it for long: without Firebase, trips can still be browsed, and a slow session finishes loading inside the app.
Future<void> startApp({
  required ApiClient apiClient,
  required Future<AuthService?> Function() setUpAuth,
}) async {
  // Arabic dates with the same digits (2026, not ٢٠٢٦) as the times, prices and seats beside them.
  DateFormat.useNativeDigitsByDefaultFor('ar', false);
  runApp(const SplashScreen());
  final auth = AuthController(
    authService: await setUpAuth().timeout(const Duration(seconds: 15), onTimeout: () => null),
    apiClient: apiClient,
  );
  await auth.sessionRestored().timeout(const Duration(seconds: 6), onTimeout: () {});
  runApp(MarineGoApp(apiClient: apiClient, auth: auth));
}
