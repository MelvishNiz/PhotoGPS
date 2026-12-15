import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ui/home_page.dart';
import 'ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const PhotoGpsApp());
}

class PhotoGpsApp extends StatelessWidget {
  const PhotoGpsApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: C.brand,
      brightness: Brightness.light,
      primary: C.brand,
      surface: Colors.white,
    );
    return MaterialApp(
      title: 'PhotoGPS',
      debugShowCheckedModeBanner: false,
      // Light mode saja
      themeMode: ThemeMode.light,
      theme: ThemeData(
        colorScheme: scheme,
        scaffoldBackgroundColor: C.bg,
        dividerColor: C.line,
        snackBarTheme: const SnackBarThemeData(backgroundColor: C.ink),
        appBarTheme: const AppBarTheme(
          backgroundColor: C.bg,
          surfaceTintColor: C.bg,
          foregroundColor: C.ink,
          elevation: 0,
          scrolledUnderElevation: 0,
          systemOverlayStyle: SystemUiOverlayStyle(
            statusBarColor: C.bg,
            statusBarIconBrightness: Brightness.dark,
            systemNavigationBarColor: Colors.white,
            systemNavigationBarIconBrightness: Brightness.dark,
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.white),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: C.line),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
      ),
      home: const HomePage(),
    );
  }
}
