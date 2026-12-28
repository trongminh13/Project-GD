import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/theme/app_typography.dart';
import 'package:ashadeep/core/widgets/app_shell.dart';
<<<<<<< HEAD
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
=======
import 'package:ashadeep/core/widgets/spokes_spinner.dart';
import 'package:ashadeep/core/widgets/web_christmas_snow_overlay.dart';
import 'package:ashadeep/core/intro/intro_gate.dart';
>>>>>>> main
import 'package:ashadeep/core/services/app_bootstrap_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter/foundation.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppTypography.initialize();
  if (!kIsWeb) {
    try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Firebase initializeApp skipped/error: $e');
    }
  }
  if (kDebugMode) {
    try {
      await dotenv.load(fileName: ".env");
    } catch (e) {
      debugPrint('.env load skipped/error: $e');
    }
  }
  runApp(const AdminApp());
}

class AdminApp extends StatefulWidget {
  const AdminApp({super.key});

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> {
  late final Future<Widget> _bootstrapFuture;
  Widget? _resolvedScreen;

  @override
  void initState() {
    super.initState();
    _bootstrapFuture = AppBootstrapService.resolveInitialScreen().then((screen) {
      if (mounted) {
        setState(() {
          _resolvedScreen = screen;
        });
      }
      return screen;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ThemeManager(),
      child: Consumer<ThemeManager>(
        builder: (context, themeManager, _) {
          return MaterialApp(
            title: 'Cổng Thông Tin Giáo Dục Đại Việt',
            debugShowCheckedModeBanner: false,
            builder: (context, child) {
<<<<<<< HEAD
              return ResponsiveWebFrame.wrap(
                context,
                child ?? const SizedBox.shrink(),
=======
              return WebChristmasSnowOverlay(
                enabled: WebChristmasSnowOverlay.shouldEnableByDefault(),
                child: child ?? const SizedBox.shrink(),
>>>>>>> main
              );
            },
            themeMode: themeManager.mode,
            theme: ThemeData(
              brightness: Brightness.light,
              primaryColor: AppColors.lightPrimary,
              scaffoldBackgroundColor: const Color(0xFFECE2C9),
              fontFamily: AppTypography.getBodyFontFamily(themeManager.educationLevel),
              textTheme: AppTypography.buildTextTheme(
                themeManager.educationLevel,
                isDark: false,
              ),
              colorScheme: const ColorScheme.light(
                primary: AppColors.lightPrimary,
                secondary: AppColors.lightSecondary,
                surface: AppColors.lightSurface,
                error: AppColors.error,
              ),
              appBarTheme: const AppBarTheme(
                backgroundColor: AppColors.lightSurface,
                foregroundColor: AppColors.lightTextPrimary,
                elevation: 0,
                surfaceTintColor: Colors.transparent,
              ),
              cardTheme: CardThemeData(
                color: AppColors.lightSurface,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.lightBorder),
                ),
              ),
              elevatedButtonTheme: ElevatedButtonThemeData(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.lightPrimary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: AppColors.lightSurfaceAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.lightBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.lightBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.lightPrimary, width: 2),
                ),
              ),
              dividerTheme: const DividerThemeData(
                color: AppColors.lightDivider,
                thickness: 1,
              ),
              pageTransitionsTheme: PageTransitionsTheme(
                builders: {
                  TargetPlatform.android: const ZoomPageTransitionsBuilder(),
                  TargetPlatform.iOS: const ZoomPageTransitionsBuilder(),
                  TargetPlatform.windows: const ZoomPageTransitionsBuilder(),
                  TargetPlatform.macOS: const ZoomPageTransitionsBuilder(),
                },
              ),
            ),
            darkTheme: ThemeData(
              brightness: Brightness.dark,
              primaryColor: AppColors.darkPrimary,
              scaffoldBackgroundColor: AppColors.darkBackground,
              fontFamily: AppTypography.getBodyFontFamily(themeManager.educationLevel),
              textTheme: AppTypography.buildTextTheme(
                themeManager.educationLevel,
                isDark: true,
              ),
              colorScheme: const ColorScheme.dark(
                primary: AppColors.darkPrimary,
                secondary: AppColors.darkSecondary,
                surface: AppColors.darkSurface,
                error: AppColors.error,
              ),
              appBarTheme: const AppBarTheme(
                backgroundColor: AppColors.darkBackground,
                foregroundColor: AppColors.darkTextPrimary,
                elevation: 0,
                surfaceTintColor: Colors.transparent,
              ),
              cardTheme: CardThemeData(
                color: AppColors.darkSurface,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.darkBorder),
                ),
              ),
              elevatedButtonTheme: ElevatedButtonThemeData(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.darkPrimary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: AppColors.darkSurfaceAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.darkBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.darkBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.darkPrimary, width: 2),
                ),
              ),
              dividerTheme: const DividerThemeData(
                color: AppColors.darkDivider,
                thickness: 1,
              ),
              pageTransitionsTheme: PageTransitionsTheme(
                builders: {
                  TargetPlatform.android: const ZoomPageTransitionsBuilder(),
                  TargetPlatform.iOS: const ZoomPageTransitionsBuilder(),
                  TargetPlatform.windows: const ZoomPageTransitionsBuilder(),
                  TargetPlatform.macOS: const ZoomPageTransitionsBuilder(),
                },
              ),
            ),
<<<<<<< HEAD
            home: _resolvedScreen ??
                FutureBuilder<Widget>(
=======
            home: IntroGate(
              ready: _bootstrapFuture,
              skipOnWeb: true,
              appName: 'Giáo Dục Đại Việt',
              tagline: 'Luôn đi cùng con đến trường',
              semanticsLabel: 'Ứng dụng nhà trường. Chạm để bỏ qua phần giới thiệu',
              skipHint: 'Chạm để bỏ qua',
              builder: (context) {
                if (_resolvedScreen != null) {
                  return _resolvedScreen!;
                }
                return FutureBuilder<Widget>(
>>>>>>> main
                  future: _bootstrapFuture,
                  builder: (context, snapshot) {
                    if (snapshot.hasData) {
                      return snapshot.data!;
                    }
                    return const Scaffold(
                      body: Stack(
                        children: [
                          Positioned.fill(child: PortalPaperBackdrop()),
                          Center(
                            child: SpokesSpinner(
                              size: 24,
                              strokeWidth: 2,
                              color: AppColors.lightPrimary,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
          );
        },
      ),
    );
  }
}
