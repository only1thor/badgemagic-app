import 'dart:async';
import 'dart:io';

import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:badgemagic/providers/usb_transfer_provider.dart';
import 'package:badgemagic/view/home_screen.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_app.dart';

class _FakeUsb extends UsbTransferProvider {
  bool found = true;
  int searches = 0;
  bool wasCancelled = false;
  // Created on first use, inside the fake clock of the test.
  late final Completer<void> halfway = Completer<void>();

  @override
  Future<void> startUsbMonitoring() async {}

  @override
  Future<bool> connectHid({bool silent = false}) async {
    searches++;
    return found;
  }

  @override
  Future<bool> writeBytes(List<int> bytes,
      {bool silent = false,
      void Function(double progress)? onProgress,
      bool Function()? isCancelled}) async {
    onProgress?.call(0.5);
    await halfway.future;
    wasCancelled = isCancelled?.call() ?? false;
    return !wasCancelled;
  }
}

void main() {
  late Directory documents;
  late InlineImageProvider images;
  late _FakeUsb usb;

  setUp(() async {
    documents = Directory.systemTemp.createTempSync('usb_transfer_test');
    PathProviderPlatform.instance = FakePathProvider(documents.path);
    SharedPreferences.setMockInitialValues(
        {'usb_transfer_enabled': true, 'badge_text': 'Hello'});
    setupLocator();
    await GetIt.instance<LocalizationService>().init(const Locale('en'));
    GetIt.instance.registerLazySingleton<BleDialogController>(
        () => BleDialogController());
    images = GetIt.instance<InlineImageProvider>();
    usb = _FakeUsb();
  });

  tearDown(() async {
    await GetIt.instance.reset();
    documents.deleteSync(recursive: true);
  });

  Future<void> pumpHome(WidgetTester tester) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(360, 780) * 3;
    tester.view.padding = const FakeViewPadding(top: 24 * 3, bottom: 48 * 3);
    addTearDown(tester.view.reset);
    await tester.runAsync(images.generateImageCache);
    images.isCacheInitialized = true;
    await tester.pumpWidget(TestApp(usb: usb, home: const HomeScreen()));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> startUsbTransfer(WidgetTester tester) async {
    await pumpHome(tester);
    await tester.tap(find.text('Transfer to badge'));
    await settle(tester);
    await tester.tap(find.byIcon(Icons.usb));
    await settle(tester);
  }

  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  final dialog = find.byType(AlertDialog);

  testWidgets('USB transfer uses the same dialog as Bluetooth', (tester) async {
    await startUsbTransfer(tester);
    expect(dialog, findsOneWidget);
    expect(find.text('Transferring…'), findsOneWidget);
    expect(
        tester
            .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator))
            .value,
        0.5);

    usb.halfway.complete();
    await settle(tester);
    expect(dialog, findsNothing);
    expect(find.text('Transferred successfully'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('USB transfer without a badge ends in an error', (tester) async {
    usb.found = false;
    await startUsbTransfer(tester);
    expect(find.text('Transferring…'), findsOneWidget);

    for (var i = 0; i < 45; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.tap(find.text('OK'));
    await settle(tester);
    expect(usb.searches, 40);
    expect(dialog, findsNothing);
    await closeApp(tester);
  });

  testWidgets('Cancel stops a USB transfer', (tester) async {
    await startUsbTransfer(tester);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(dialog, findsNothing);

    usb.halfway.complete();
    await settle(tester);
    expect(usb.wasCancelled, isTrue);
    expect(find.text('Transferred successfully'), findsNothing);
    await closeApp(tester);
  });
}
