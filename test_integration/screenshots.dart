import 'dart:io';
import 'package:badgemagic/view/widgets/badge_clipart_picker.dart';
import 'package:badgemagic/view/widgets/draw_badge.dart';
import 'package:extended_text_field/extended_text_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:badgemagic/main.dart' as app;
import 'package:badgemagic/constants.dart';
import 'utils.dart';

void main() async {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    return Future(() async {
      WidgetsApp.debugAllowBannerOverride = false; // Hide the debug banner
      if (Platform.isAndroid) {
        await binding.convertFlutterSurfaceToImage();
      }
    });
  });

  group('E2E Group', () {
    testWidgets('Take Screenshots', (tester) async {
      app.main();

      // The preview is always animated, so pumpAndSettle would never end.
      Future<void> settle() async {
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<void> tapAndSettle(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await settle();
      }

      final inputField = find.byType(ExtendedTextField);
      Future<void> typeMessage(String text) async {
        await tapAndSettle(inputField);
        tester.testTextInput.enterText(text);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await settle();
      }

      await pumpUntilFound(
          tester, find.byKey(const ValueKey(homeScreenTitleKey)));
      await settle();
      await binding.takeScreenshot('1_home_screen');

      await tapAndSettle(find.text('Fixed'));
      await typeMessage('Hello');
      await binding.takeScreenshot('2_text_badge');
      await tapAndSettle(find.text('Save'));

      await tapAndSettle(find.text('New badge').last);
      await tapAndSettle(find.byIcon(Icons.tag_faces_outlined));
      final clipart = find.descendant(
          of: find.byType(BadgeClipartPicker), matching: find.byType(Image));
      await tapAndSettle(clipart.at(18));
      await tapAndSettle(find.byIcon(Icons.close));
      await binding.takeScreenshot('3_emoji_badge');
      await tapAndSettle(find.text('Save'));

      await tapAndSettle(find.text('Invert'));
      await binding.takeScreenshot('4_inverted_emoji_badge');
      await tapAndSettle(find.text('Invert'));

      await tapAndSettle(find.text('Saved'));
      await pumpUntilFound(
          tester, find.byKey(const ValueKey(savedBadgeScreen)));
      await binding.takeScreenshot('5_saved_badges');
      await tapAndSettle(find.text('Select'));
      await tapAndSettle(find.byType(Checkbox).first);
      await binding.takeScreenshot('6_saved_badges_clicked');

      await tapAndSettle(find.text('Clipart'));
      await tapAndSettle(find.text('Draw new'));
      await pumpUntilFound(tester, find.byKey(const ValueKey(drawBadgeScreen)));
      final badge = find.byType(BMBadge);
      await tester.drag(badge, const Offset(50, 0));
      await tester.drag(badge, const Offset(-50, 0));
      await settle();
      await binding.takeScreenshot('7_draw_badge');
    });
  });
}
