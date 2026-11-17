import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'services/api_client.dart';

void main() {
  runApp(MarineGoApp(apiClient: ApiClient(baseUrl: apiBaseUrl)));
}
