import 'dart:io';

import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:badgemagic/view/saved_screen.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_ble/universal_ble.dart';

import 'test_app.dart';

class _FakeBle extends UniversalBlePlatform {
  int scans = 0;
  bool scanFails = false;

  @override
  Future<AvailabilityState> getBluetoothAvailabilityState() async =>
      AvailabilityState.poweredOn;

  @override
  Future<void> startScan(
      {ScanFilter? scanFilter, PlatformConfig? platformConfig}) async {
    scans++;
    if (scanFails) throw Exception('scan refused');
  }

  @override
  Future<void> stopScan() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
  late InlineImageProvider images;
  late _FakeBle ble;
  late Directory documents;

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

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    documents = Directory.systemTemp.createTempSync('saved_badge_transfer');
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, (_) async => documents.path);
    ble = _FakeBle();
    UniversalBle.setInstance(ble);
    UniversalBle.queueType = QueueType.none;
    setupLocator();
    await GetIt.instance<LocalizationService>().init(const Locale('en'));
    GetIt.instance.registerLazySingleton<BleDialogController>(
        () => BleDialogController());
    images = GetIt.instance<InlineImageProvider>();
    images.savedBadgeCache = [
      for (final name in ['a', 'b', 'c']) MapEntry('$name.json', badge()),
    ];
  });

  tearDown(() async {
    await GetIt.instance.reset();
    documents.deleteSync(recursive: true);
  });

  /// Lets real file access and the fake clock move on together.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(360, 780) * 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const TestApp(home: SavedScreen()));
    await settle(tester);
  }

  final transferButton = find.text('Transfer (2)');

  Future<void> selectFirstTwo(WidgetTester tester) async {
    await tester.tap(find.text('Select'));
    await settle(tester);
    expect(transferButton, findsNothing);
    await tester.tap(find.byType(Checkbox).at(0));
    await tester.tap(find.byType(Checkbox).at(1));
    await settle(tester);
  }

  final dialog = find.byType(AlertDialog);

  Future<void> expectSearchThenError(WidgetTester tester) async {
    expect(ble.scans, 1);
    expect(dialog, findsOneWidget);
    expect(find.text('Transferring…'), findsOneWidget);
    expect(find.widgetWithText(AlertDialog, 'Cancel'), findsOneWidget);

    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(
        find.text('Badge not found. Turn it on, put it in Bluetooth mode '
            'and try again.'),
        findsOneWidget);
    expect(find.text('OK'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await settle(tester);
    expect(dialog, findsNothing);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('Transfer shows the transfer dialog for several badges',
      (tester) async {
    await pumpScreen(tester);
    await selectFirstTwo(tester);
    await tester.tap(transferButton);
    await settle(tester);
    await expectSearchThenError(tester);
  });

  testWidgets('A failed scan does not say the badge is missing',
      (tester) async {
    ble.scanFails = true;
    await pumpScreen(tester);
    await selectFirstTwo(tester);
    await tester.tap(transferButton);
    await settle(tester);
    expect(find.text('Scan error occurred'), findsOneWidget);
    expect(find.textContaining('Badge not found'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Dialog closes by itself after a successful transfer',
      (tester) async {
    await pumpScreen(tester);
    await selectFirstTwo(tester);
    await tester.tap(transferButton);
    await settle(tester);
    expect(dialog, findsOneWidget);

    GetIt.instance<BleDialogController>()
        .update(BleDialogStatus.success, 'ignored');
    await settle(tester);
    expect(dialog, findsNothing);
    expect(find.text('Transferred successfully'), findsOneWidget);
    expect(find.byType(SavedScreen), findsOneWidget);

    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Late success after Cancel keeps the screen', (tester) async {
    await pumpScreen(tester);
    await selectFirstTwo(tester);
    await tester.tap(transferButton);
    await settle(tester);
    await tester
        .tap(find.descendant(of: dialog, matching: find.text('Cancel')));
    await tester.pump(const Duration(milliseconds: 20));
    GetIt.instance<BleDialogController>()
        .update(BleDialogStatus.success, 'ignored');
    await settle(tester);
    expect(find.byType(SavedScreen), findsOneWidget);
    expect(find.text('Transferred successfully'), findsNothing);
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Success leaves a dialog on top open', (tester) async {
    await pumpScreen(tester);
    await selectFirstTwo(tester);
    await tester.tap(transferButton);
    await settle(tester);
    showDialog<void>(
        context: tester.element(find.text('Transferring…')),
        builder: (_) => const SimpleDialog(title: Text('On top')));
    await settle(tester);
    GetIt.instance<BleDialogController>()
        .update(BleDialogStatus.success, 'ignored');
    await settle(tester);
    expect(find.text('On top'), findsOneWidget);
    expect(find.text('Transferring…'), findsNothing);
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Transfer on a card shows the transfer dialog', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.text('Transfer').first);
    await settle(tester);
    await expectSearchThenError(tester);
  });
}
