import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const navy = Color(0xFF0A1628);
  static const navyLight = Color(0xFF1F3656);
  static const ocean = Color(0xFF0077B6);
  static const cyan = Color(0xFF00B4D8);
  static const mint = Color(0xFF06D6A0);
  static const gold = Color(0xFFC97800);
  static const background = Color(0xFFF5F8FC);
  static const outline = Color(0xFFE0E6EE);
  static const muted = Color(0xFF5A6B85);
  static const error = Color(0xFFC62828);

  /// Ocean teal: the accent for primary actions and highlights on management screens.
  static const teal = Color(0xFF0E7C86);
  static const tealSoft = Color(0xFFE3F3F4);
  static const success = Color(0xFF0B7A5B);

  /// A quiet surface for grouped details inside a card.
  static const surfaceMuted = Color(0xFFF2F6FA);
  static const ink = Color(0xFF14233A);
}

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

abstract final class AppRadius {
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 20;
  static const double pill = 999;
}

ThemeData buildAppTheme() {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: AppColors.ocean,
    primary: AppColors.navy,
    secondary: AppColors.ocean,
    surface: Colors.white,
    error: AppColors.error,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.navy,
      foregroundColor: Colors.white,
      centerTitle: false,
    ),
    // Tabs sit on the navy app bar, where the default (navy) label could not be read.
    tabBarTheme: const TabBarThemeData(
      labelColor: Colors.white,
      unselectedLabelColor: Colors.white70,
      indicatorColor: AppColors.cyan,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: shape.copyWith(side: const BorderSide(color: AppColors.outline)),
    ),
    chipTheme: const ChipThemeData(
      selectedColor: AppColors.navy,
      side: BorderSide(color: AppColors.outline),
      showCheckmark: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide.none,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: shape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), shape: shape),
    ),
  );
}
