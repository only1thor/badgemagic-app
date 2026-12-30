import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/others/globals.dart' as globals;
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:badgemagic/providers/editor_session.dart';
import 'package:badgemagic/providers/font_provider.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/speed_dial_provider.dart';
import 'package:badgemagic/providers/theme_provider.dart';
import 'package:badgemagic/providers/usb_transfer_provider.dart';
import 'package:badgemagic/theme/app_theme.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as flutter_localizations;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:provider/provider.dart';

class FakePathProvider extends PathProviderPlatform {
  final String path;

  FakePathProvider(this.path);

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

/// [home] with the providers, theme and languages of the real app.
class TestApp extends StatelessWidget {
  final Widget home;
  final UsbTransferProvider? usb;

  const TestApp({super.key, required this.home, this.usb});

  @override
  Widget build(BuildContext context) {
    final getIt = GetIt.instance;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider.value(value: getIt<InlineImageProvider>()),
        ChangeNotifierProvider.value(value: getIt<FontProvider>()),
        ChangeNotifierProvider.value(value: getIt<BadgeScanProvider>()),
        ChangeNotifierProvider(create: (_) => AnimationBadgeProvider()),
        ChangeNotifierProvider(
            create: (context) =>
                SpeedDialProvider(context.read<AnimationBadgeProvider>())),
        ChangeNotifierProvider(
            create: (context) => EditorSession(
                  images: context.read<InlineImageProvider>(),
                  preview: context.read<AnimationBadgeProvider>(),
                  speedProvider: context.read<SpeedDialProvider>(),
                )),
        ChangeNotifierProvider<UsbTransferProvider>(
            create: (_) => usb ?? UsbTransferProvider()),
      ],
      child: ScreenUtilInit(
        designSize: const Size(360, 690),
        builder: (context, _) => MaterialApp(
          scaffoldMessengerKey: globals.scaffoldMessengerKey,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: context.watch<ThemeProvider>().mode,
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            flutter_localizations.GlobalMaterialLocalizations.delegate,
          ],
          home: home,
        ),
      ),
    );
  }
}

extension TestAppTester on WidgetTester {
  void setScreen(Size size, {double navigationBar = 48}) {
    view.devicePixelRatio = 3;
    view.physicalSize = size * 3;
    view.padding = FakeViewPadding(top: 24 * 3, bottom: navigationBar * 3);
    addTearDown(view.reset);
  }

  /// Lets real file access and the fake clock move on together. The preview
  /// is animated all the time, so pumpAndSettle would never end.
  Future<void> settle({int rounds = 12}) async {
    for (var i = 0; i < rounds; i++) {
      await runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)));
      await pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> waitFor(bool Function() isReady) async {
    for (var i = 0; i < 100 && !isReady(); i++) {
      await settle(rounds: 1);
    }
    expect(isReady(), isTrue);
  }

  Future<void> closeApp() async {
    await pumpWidget(const SizedBox());
    await pump(const Duration(seconds: 7));
  }
}
