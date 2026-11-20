import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

abstract final class AppTheme {
  static final light = _create(Brightness.light);
  static final dark = _create(Brightness.dark);

  static ThemeData _create(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final primary = dark ? AppTokens.darkPrimary : AppTokens.primary;
    final paper = dark ? AppTokens.darkPaper : AppTokens.paper;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: brightness,
        ).copyWith(
          primary: primary,
          onPrimary: dark ? AppTokens.darkOnPrimary : AppTokens.onPrimary,
          primaryContainer: dark
              ? AppTokens.darkPrimarySoft
              : AppTokens.primarySoft,
          onPrimaryContainer: primary,
          secondary: dark ? AppTokens.darkLamp : AppTokens.lamp,
          surface: dark ? AppTokens.darkSurface : AppTokens.surface,
          surfaceContainerHighest: dark
              ? AppTokens.darkSurface2
              : AppTokens.surface2,
          onSurface: dark ? AppTokens.darkInk : AppTokens.ink,
          onSurfaceVariant: dark ? AppTokens.darkInk2 : AppTokens.ink2,
          outlineVariant: dark ? AppTokens.darkLine : AppTokens.line,
          error: dark ? AppTokens.darkDanger : AppTokens.danger,
        );
    return ThemeData(
      colorScheme: scheme,
      fontFamily: 'Be Vietnam Pro',
      scaffoldBackgroundColor: paper,
      appBarTheme: AppBarThemeData(
        backgroundColor: paper,
        surfaceTintColor: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primaryContainer,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, AppTokens.tapTarget),
          shape: const StadiumBorder(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, AppTokens.tapTarget),
          shape: const StadiumBorder(),
        ),
      ),
    );
  }
}
