import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'services/api_client.dart';
import 'services/auth_controller.dart';
import 'services/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final apiClient = ApiClient(baseUrl: apiBaseUrl);
  final authService = await setUpFirebaseAuth();
  runApp(MarineGoApp(
    apiClient: apiClient,
    auth: AuthController(authService: authService, apiClient: apiClient),
  ));
}
