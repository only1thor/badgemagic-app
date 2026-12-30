import 'dart:math' as math;

import 'package:badgemagic/utils/screen_orientation.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/font_provider.dart';
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/editor_session.dart';
import 'package:badgemagic/providers/speed_dial_provider.dart';
import 'package:badgemagic/providers/theme_provider.dart';
import 'package:badgemagic/providers/usb_transfer_provider.dart';
import 'package:badgemagic/theme/app_theme.dart';
import 'package:badgemagic/view/about_us_screen.dart';
import 'package:badgemagic/view/draw_badge_screen.dart';
import 'package:badgemagic/view/app_shell.dart';
import 'package:badgemagic/view/settings_screen.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as flutter_localizations;
import 'l10n/app_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:badgemagic/others/globals.dart' as globals;
import 'package:badgemagic/others/localization_service.dart';

Future<void> main() async {
  setupLocator();
  WidgetsFlutterBinding.ensureInitialized();

  final localizationService = getIt<LocalizationService>();
  getIt.registerLazySingleton<BleDialogController>(() => BleDialogController());
  final saved = await localizationService.loadSavedLocale();
  appLocale.value = const Locale('en');
  await localizationService.init(appLocale.value ?? const Locale('en'));
  if (saved != null && saved.languageCode != 'en') {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      appLocale.value = saved;
      await localizationService.updateLocale(saved);
    });
  }

  setDefaultOrientations();

  final themeProvider = await ThemeProvider.load();

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: themeProvider),
      ChangeNotifierProvider<InlineImageProvider>(
          create: (context) => getIt<InlineImageProvider>()),
      ChangeNotifierProvider<FontProvider>(
          create: (context) => getIt<FontProvider>()),
      ChangeNotifierProvider<BadgeScanProvider>(
        create: (_) => getIt<BadgeScanProvider>(),
      ),
      ChangeNotifierProvider<AnimationBadgeProvider>(
        create: (_) => AnimationBadgeProvider(),
      ),
      ChangeNotifierProvider<SpeedDialProvider>(
        create: (ctx) => SpeedDialProvider(ctx.read<AnimationBadgeProvider>()),
      ),
      ChangeNotifierProvider<EditorSession>(
        create: (ctx) => EditorSession(
          images: ctx.read<InlineImageProvider>(),
          preview: ctx.read<AnimationBadgeProvider>(),
          speedProvider: ctx.read<SpeedDialProvider>(),
        ),
      ),
      ChangeNotifierProvider(create: (_) => UsbTransferProvider()),
    ],
    child: const MyApp(),
  ));
}

final ValueNotifier<Locale?> appLocale = ValueNotifier<Locale?>(null);

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) =>
          _buildApp(context, constraints.biggest),
    );
  }

  Widget _buildApp(BuildContext context, Size window) {
    const double phoneMaxWidth = 480.0;
    const double phoneDiagonal = 859.0;
    const double minDesktopScale = 1.0;
    const double maxDesktopScale = 2.0;

    final double w =
        window.width.isFinite && window.width > 0 ? window.width : 360.0;
    final double h =
        window.height.isFinite && window.height > 0 ? window.height : 690.0;

    final Size designSize;
    if (w <= phoneMaxWidth) {
      designSize = const Size(360, 690);
    } else {
      final double scale = (math.sqrt(w * w + h * h) / phoneDiagonal)
          .clamp(minDesktopScale, maxDesktopScale);
      designSize = Size(w / scale, h / scale);
    }

    return ScreenUtilInit(
      designSize: designSize,
      builder: (context, child) {
        return ValueListenableBuilder<Locale?>(
          valueListenable: appLocale,
          builder: (context, locale, _) {
            if (locale != null) {
              getIt<LocalizationService>().updateLocale(locale);
            }
            return MaterialApp(
              scaffoldMessengerKey: globals.scaffoldMessengerKey,
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: context.watch<ThemeProvider>().mode,
              locale: locale ?? const Locale('en'),
              localizationsDelegates: <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
                ...flutter_localizations.GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: const [
                Locale('en'),
                Locale('hi'),
                Locale('it'),
                Locale('ru'),
                Locale('bn'),
              ],
              initialRoute: '/',
              routes: {
                '/': (context) => const AppShell(),
                '/drawBadge': (context) => const DrawBadge(),
                '/aboutUs': (context) => const AboutUsScreen(),
                '/settings': (context) => const SettingsScreen(),
              },
            );
          },
        );
      },
    );
  }
}
