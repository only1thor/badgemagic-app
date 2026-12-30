import 'dart:io';

import 'package:badgemagic/models/clipart.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/editor_session.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:badgemagic/view/app_shell.dart';
import 'package:badgemagic/view/draw_badge_screen.dart';
import 'package:badgemagic/view/home_screen.dart';
import 'package:badgemagic/view/saved_screen.dart';
import 'package:badgemagic/view/widgets/badge_clipart_picker.dart';
import 'package:badgemagic/view/widgets/draw_badge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_app.dart';

void main() {
  late Directory documents;
  late InlineImageProvider images;

  setUp(() async {
    documents = Directory.systemTemp.createTempSync('app_shell_test');
    PathProviderPlatform.instance = FakePathProvider(documents.path);
    SharedPreferences.setMockInitialValues({});
    setupLocator();
    await GetIt.instance<LocalizationService>().init(const Locale('en'));
    images = GetIt.instance<InlineImageProvider>();
  });

  tearDown(() async {
    await GetIt.instance.reset();
    documents.deleteSync(recursive: true);
  });

  Future<EditorSession> pumpApp(WidgetTester tester,
      {Size screen = const Size(360, 780)}) async {
    tester.setScreen(screen);
    await tester.runAsync(images.generateImageCache);
    await tester.pumpWidget(const TestApp(home: AppShell()));
    await tester.settle();
    return tester.element(find.byType(HomeScreen)).read<EditorSession>();
  }

  testWidgets('A badge is saved without a dialog and opened again',
      (tester) async {
    final session = await pumpApp(tester);
    session.text.text = 'Hello';
    await tester.settle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.waitFor(() => session.name == 'Hello');
    await tester.settle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Unsaved changes'), findsNothing);

    await tester.tap(find.byIcon(Icons.add).first);
    await tester.waitFor(() => session.name == null);
    await tester.settle();
    await tester.tap(find.text('Saved'));
    await tester.settle();
    await tester.tap(find.descendant(
        of: find.byType(SavedScreen), matching: find.text('Hello')));
    await tester.waitFor(() => session.name == 'Hello');
    await tester.settle();
    expect(find.text('Transfer to badge').hitTestable(), findsOneWidget);
    await tester.closeApp();
  });

  testWidgets('Deleting a badge can be undone', (tester) async {
    final session = await pumpApp(tester);
    session.text.text = 'Hello';
    await tester.runAsync(() => session.save(fallbackName: 'Badge'));
    await tester.tap(find.text('Saved'));
    await tester.settle();
    await tester.tap(find.byTooltip('More options'));
    await tester.settle();
    await tester.tap(find.text('Delete'));
    await tester.waitFor(() => images.savedBadgeCache.isEmpty);
    await tester.settle();
    await tester.tap(find.text('Undo'));
    await tester.waitFor(() => images.savedBadgeCache.isNotEmpty);
    await tester.closeApp();
  });

  testWidgets('The speed is set with a slider', (tester) async {
    final session = await pumpApp(tester);
    expect(find.text('1 of 8'), findsOneWidget);
    await tester.drag(find.byType(Slider), const Offset(600, 0));
    await tester.settle();
    expect(session.draft.speed, 8);
    expect(find.text('8 of 8'), findsOneWidget);
    await tester.closeApp();
  });

  testWidgets('A drawing from the picker ends up in the message',
      (tester) async {
    final session = await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.tag_faces_outlined));
    await tester.settle();
    await tester.tap(find.byTooltip('Draw new'));
    await tester.settle();
    tester.view.physicalSize = const Size(780, 360) * 3;
    await tester.settle();
    final drawing = tester.widget<BMBadge>(find.byType(BMBadge)).provider;
    drawing.pushToUndoStack();
    drawing.setCell(5, 20, true);
    drawing.setCell(5, 22, true);
    await tester.settle();
    expect(find.text('5 pixels wide'), findsOneWidget);
    await tester.tap(find.text('3'));
    await tester.settle();
    expect(find.text('9 pixels wide'), findsOneWidget);
    await tester.tap(find.text('0'));
    await tester.settle();
    expect(find.text('3 pixels wide'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.settle();
    await tester.enterText(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField)),
        'dots');
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextButton, 'Save')));
    await tester.waitFor(() => images.clipartsCache.isNotEmpty);
    await tester.settle();
    expect(find.byType(DrawBadge), findsNothing);
    expect(find.byType(BadgeClipartPicker), findsOneWidget);
    expect(session.text.text, contains('<<'));
    expect(images.clipartsCache.values.single.width, 3);
    await tester.closeApp();
  });

  testWidgets('Leaving a changed drawing asks first', (tester) async {
    tester.setScreen(const Size(780, 360));
    await tester.pumpWidget(TestApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => DrawBadge(
                    filename: 'x.json',
                    clipart: Clipart(pixels: [
                      [1]
                    ], padding: 2),
                  ))),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.settle();
    for (final changes in [false, true]) {
      await tester.tap(find.text('open'));
      await tester.settle();
      expect(find.text('5 pixels wide'), findsOneWidget);
      if (changes) {
        await tester.tap(find.text('0'));
        await tester.settle();
      }
      await tester.binding.handlePopRoute();
      await tester.settle();
      if (changes) {
        await tester.tap(find.text('Discard'));
        await tester.settle();
      }
      expect(find.byType(DrawBadge), findsNothing);
    }
    await tester.closeApp();
  });

  testWidgets('Wide windows show the saved badges next to the editor',
      (tester) async {
    await tester.runAsync(() => FileHelper().saveClipart(
        Clipart(pixels: const [
          [1]
        ]),
        'dot'));
    final session = await pumpApp(tester, screen: const Size(1200, 800));
    expect(find.byType(SavedScreen).hitTestable(), findsOneWidget);
    expect(find.byType(NavigationRail), findsOneWidget);
    session.text.text = 'Kept';
    tester.view.physicalSize = const Size(400, 800) * 3;
    await tester.settle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(session.text.text, 'Kept');
    expect(tester.takeException(), isNull);
    await tester.closeApp();
  });

  testWidgets('A large phone keeps the bottom bar when it is turned',
      (tester) async {
    await pumpApp(tester, screen: const Size(440, 956));
    tester.view.physicalSize = const Size(956, 440) * 3;
    tester.view.padding =
        const FakeViewPadding(left: 62 * 3, right: 62 * 3, bottom: 21 * 3);
    await tester.settle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.closeApp();
  });

  testWidgets('Settings switch the app to the dark theme', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Settings'));
    await tester.settle();
    await tester.tap(find.text('Dark'));
    await tester.settle();
    expect(Theme.of(tester.element(find.text('Dark'))).brightness,
        Brightness.dark);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'dark');
    await tester.closeApp();
  });

  for (final size in const [
    Size(320, 480),
    Size(360, 780),
    Size(844, 390),
    Size(780, 360)
  ]) {
    testWidgets('Nothing overflows at $size with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final session = await pumpApp(tester, screen: size);
      session.text.text = 'Hello';
      await tester.runAsync(() => session.save(fallbackName: 'Badge'));
      await tester.settle();
      for (final page in ['Saved', 'Settings', 'Create']) {
        final target = find.text(page);
        if (target.evaluate().isEmpty) continue;
        await tester.tap(target.last);
        await tester.settle();
        expect(tester.takeException(), isNull, reason: page);
      }
      session.showAnimations();
      await tester.settle();
      expect(tester.takeException(), isNull);
      await tester.closeApp();
    });
  }
}
