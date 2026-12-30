import 'package:badgemagic/models/clipart.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:badgemagic/view/about_us_screen.dart';
import 'package:badgemagic/view/draw_badge_screen.dart';
import 'package:badgemagic/view/saved_screen.dart';
import 'package:badgemagic/view/settings_screen.dart';
import 'package:badgemagic/view/widgets/saved_badge_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_app.dart';

const double _systemBarHeight = 48;
const Size _screenSize = Size(360, 780);
const double _visibleBottom = 780 - _systemBarHeight;

void main() {
  late InlineImageProvider images;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    setupLocator();
    await GetIt.instance<LocalizationService>().init(const Locale('en'));
    images = GetIt.instance<InlineImageProvider>();
  });

  tearDown(() => GetIt.instance.reset());

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = _screenSize * 3;
    tester.view.padding =
        const FakeViewPadding(top: 24 * 3, bottom: _systemBarHeight * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TestApp(home: screen));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Map<String, dynamic> badge() => {
        'messages': [
          {
            'text': ['00386CC6C6FEC6C6C6C600'],
            'flash': false,
            'marquee': false,
            'speed': '0x70',
            'mode': '0x04',
            'invert': false,
          }
        ],
      };

  testWidgets('Transfer button stays above the system navigation bar',
      (tester) async {
    images.savedBadgeCache = [
      for (var i = 0; i < 6; i++) MapEntry('badge$i.json', badge()),
    ];
    await pumpScreen(tester, const SavedScreen());
    await tester.longPress(find.byType(SavedBadgeCard).first);
    await tester.pump(const Duration(milliseconds: 300));

    final button = find.widgetWithText(FilledButton, 'Transfer (1)');
    expect(tester.getRect(button).bottom, lessThanOrEqualTo(_visibleBottom));

    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getRect(find.byType(SavedBadgeCard).last).bottom,
        lessThanOrEqualTo(tester.getRect(button).top));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Shape options stay above the system navigation bar',
      (tester) async {
    await pumpScreen(tester, const DrawBadge());
    await tester.tap(find.text('Shapes'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.getRect(find.widgetWithText(ChoiceChip, 'Circle')).bottom,
        lessThanOrEqualTo(_visibleBottom));
  });

  testWidgets('Last saved clipart scrolls above the system navigation bar',
      (tester) async {
    images.clipartsCache = {
      for (var i = 0; i < 30; i++)
        'clip$i.json':
            Clipart(pixels: List.generate(11, (_) => List.filled(11, 1))),
    };
    await pumpScreen(tester, const SavedScreen(showsClipart: true));
    await tester.drag(find.byType(GridView), const Offset(0, -5000));
    await tester.pump(const Duration(seconds: 1));

    expect(tester.getRect(find.byTooltip('More options').last).bottom,
        lessThanOrEqualTo(_visibleBottom));
  });

  testWidgets('About page scrolls above the system navigation bar',
      (tester) async {
    await pumpScreen(tester, const AboutUsScreen());
    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(0, -3000));
    await tester.pump(const Duration(seconds: 1));

    expect(tester.getRect(find.byType(ListTile).last).bottom,
        lessThanOrEqualTo(_visibleBottom));
  });

  testWidgets('Last setting scrolls above the system navigation bar',
      (tester) async {
    await pumpScreen(tester, const SettingsScreen());
    await tester.settle();
    await tester.drag(find.byType(ListView), const Offset(0, -5000));
    await tester.pump(const Duration(seconds: 1));

    expect(tester.getRect(find.widgetWithText(ListTile, 'About Us')).bottom,
        lessThanOrEqualTo(_visibleBottom));
    await tester.closeApp();
  });
}
