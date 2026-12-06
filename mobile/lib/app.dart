import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'screens/home_screen.dart';
import 'screens/trip_details_screen.dart';
import 'services/api_client.dart';
import 'services/auth_controller.dart';
import 'theme/app_theme.dart';

class MarineGoApp extends StatefulWidget {
  const MarineGoApp({super.key, required this.apiClient, required this.auth});

  final ApiClient apiClient;
  final AuthController auth;

  @override
  State<MarineGoApp> createState() => _MarineGoAppState();
}

class _MarineGoAppState extends State<MarineGoApp> {
  Locale _locale = const Locale('ar');

  void _toggleLanguage() {
    setState(() {
      _locale = _locale.languageCode == 'ar' ? const Locale('en') : const Locale('ar');
    });
  }

  /// Built from the current settings each time, so routes follow a rebuilt app.
  Widget _home() => HomeScreen(apiClient: widget.apiClient, auth: widget.auth, onToggleLanguage: _toggleLanguage);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      locale: _locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      onGenerateRoute: (settings) => MaterialPageRoute<void>(builder: (context) => _home(), settings: settings),
      // A shared trip link (`https://…/#/trips/<id>`) opens that trip over the home screen; back returns home.
      onGenerateInitialRoutes: (initialRoute) {
        final tripId = sharedTripId(initialRoute);
        return [
          MaterialPageRoute<void>(builder: (context) => _home()),
          if (tripId != null)
            MaterialPageRoute<void>(
              builder: (context) => SharedTripScreen(
                tripId: tripId,
                apiClient: widget.apiClient,
                auth: widget.auth,
                onToggleLanguage: _toggleLanguage,
              ),
            ),
        ];
      },
    );
  }
}
