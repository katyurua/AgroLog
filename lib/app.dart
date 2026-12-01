import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'providers/agro_provider.dart';
import 'ui/screens/home_shell.dart';

class AgroLogApp extends StatelessWidget {
  const AgroLogApp({super.key});

  ThemeData _buildTheme(Brightness brightness, {bool oled = false}) {
    final cs = ColorScheme.fromSeed(
      seedColor: const Color(0xFF2E7D32),
      brightness: brightness,
    );

    final effectiveCs = oled
        ? cs.copyWith(
            surface: Colors.black,
            surfaceContainerLowest: Colors.black,
            surfaceContainerLow: const Color(0xFF080808),
            surfaceContainer: const Color(0xFF0C0C0C),
            surfaceContainerHigh: const Color(0xFF141414),
            surfaceContainerHighest: const Color(0xFF1C1C1C),
          )
        : cs;

    return ThemeData(
      useMaterial3: true,
      visualDensity: VisualDensity.compact,
      colorScheme: effectiveCs,
      scaffoldBackgroundColor: oled ? Colors.black : null,
      appBarTheme: oled
          ? const AppBarTheme(
              backgroundColor: Colors.black,
              surfaceTintColor: Colors.transparent,
            )
          : null,
      navigationBarTheme: oled
          ? const NavigationBarThemeData(backgroundColor: Colors.black)
          : null,
      navigationRailTheme: oled
          ? const NavigationRailThemeData(backgroundColor: Colors.black)
          : null,
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: effectiveCs.onSurface),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(foregroundColor: effectiveCs.onSurface),
      ),
      tabBarTheme: TabBarTheme(
        labelColor: effectiveCs.onSurface,
        unselectedLabelColor: effectiveCs.onSurfaceVariant,
      ),
      chipTheme: ChipThemeData(
        labelStyle: TextStyle(color: effectiveCs.onSurface),
      ),
      listTileTheme: const ListTileThemeData(
        dense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      ),
      cardTheme: CardTheme(
        elevation: 0,
        color: oled ? const Color(0xFF0A0A0A) : null,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: effectiveCs.outlineVariant),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeSetting =
        context.select<AgroProvider, String>((p) => p.themeModeSetting);

    final ThemeMode mode = switch (themeSetting) {
      'light' => ThemeMode.light,
      'dark' || 'oled' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    return MaterialApp(
      title: 'AgroLog 农艺园艺记录',
      debugShowCheckedModeBanner: false,
      themeMode: mode,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark, oled: themeSetting == 'oled'),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('zh', 'CN'),
        Locale('en', 'US'),
      ],
      home: const HomeShell(),
    );
  }
}
