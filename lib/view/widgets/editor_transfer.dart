import 'dart:io' show Platform;

import 'package:badgemagic/badge_effect/flash_effect.dart';
import 'package:badgemagic/badge_effect/invert_led_effect.dart';
import 'package:badgemagic/badge_effect/marquee_effect.dart';
import 'package:badgemagic/communication/completed_state.dart';
import 'package:badgemagic/communication/datagenerator.dart';
import 'package:badgemagic/communication/transfer_cancellation.dart';
import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/providers/badge_message_provider.dart';
import 'package:badgemagic/providers/editor_session.dart';
import 'package:badgemagic/providers/usb_transfer_provider.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog_controller.dart';
import 'package:badgemagic/view/widgets/transfer_dialog.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sends the badge that is open in the editor over Bluetooth or USB.
class EditorTransfer {
  final BuildContext context;
  final EditorSession session;
  final BadgeMessageProvider badgeData;
  final AppLocalizations l10n;

  EditorTransfer({
    required this.context,
    required this.session,
    required this.badgeData,
  }) : l10n = context.l10n;

  static bool get _supportsUsb =>
      Platform.isAndroid ||
      Platform.isWindows ||
      Platform.isLinux ||
      Platform.isMacOS;

  /// Sends the badge, after asking how if USB transfers are turned on.
  Future<void> start() async {
    final usbProvider = context.read<UsbTransferProvider>();
    final prefs = await SharedPreferences.getInstance();
    if (!context.mounted) return;

    final usbEnabled =
        _supportsUsb && (prefs.getBool('usb_transfer_enabled') ?? false);
    if (!usbEnabled) return _sendViaBluetooth();

    FocusManager.instance.primaryFocus?.unfocus();
    final useUsb = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.chooseTransferMethod,
                style: Theme.of(sheetContext).textTheme.titleMedium),
            ListTile(
              leading: const Icon(Icons.bluetooth),
              title: const Text('Bluetooth'),
              onTap: () => Navigator.pop(sheetContext, false),
            ),
            ListTile(
              leading: const Icon(Icons.usb),
              title: const Text('USB'),
              onTap: () => Navigator.pop(sheetContext, true),
            ),
          ],
        ),
      ),
    );
    if (useUsb == null || !context.mounted) return;
    if (useUsb) {
      await runWithTransferDialog<void>(
          context, () => _sendViaUsb(usbProvider));
    } else {
      await _sendViaBluetooth();
    }
  }

  Future<void> _sendViaBluetooth() async {
    final result = await runWithTransferDialog<CompletedState>(
      context,
      () {
        final imported =
            session.draft.isAnimation ? null : session.importedBadge;
        if (imported != null) {
          return badgeData.checkAndTransfer(
              null, null, null, null, null, null, imported, true, context);
        }
        return session.preview.handleAnimationTransfer(
          badgeData: badgeData,
          inlineImageProvider: session.images,
          speedDialProvider: session.speedProvider,
          flash: session.preview.isEffectActive(FlashEffect()),
          marquee: session.preview.isEffectActive(MarqueeEffect()),
          invert: session.preview.isEffectActive(InvertLEDEffect()),
          context: context,
        );
      },
    );
    if (result != null && result.isSuccess && result.isNextGen) {
      session.preview.setNgConnected(true,
          manager: badgeData.deviceManager,
          device: badgeData.deviceManager?.connectedDevice);
    }
  }

  Future<List<int>?> _messagePayload() async {
    final imported = session.importedBadge;
    if (imported != null) {
      final data = FileHelper().jsonToData(imported);
      final chunks = await DataTransferManager(data).generateDataChunk();
      return chunks.expand((chunk) => chunk).toList();
    }
    return session.preview.generateLegacyPayload(
      text: session.text.text,
      flash: session.preview.isEffectActive(FlashEffect()),
      marquee: session.preview.isEffectActive(MarqueeEffect()),
      invert: session.preview.isEffectActive(InvertLEDEffect()),
      speed: session.draft.speed,
      badgeData: badgeData,
    );
  }

  Future<void> _sendViaUsb(UsbTransferProvider usbProvider) async {
    final dialogController = GetIt.instance<BleDialogController>();
    final cancellation = TransferCancellation.startNew();

    void fail(String message) {
      if (cancellation.isCancelled) return;
      dialogController.update(BleDialogStatus.error, message);
    }

    List<int>? generatedData;
    if (session.draft.isAnimation) {
      generatedData = await session.preview.generateAnimationUsbPayload(
        badgeData,
        session.draft.speed,
      );
      if (generatedData == null || generatedData.isEmpty) {
        fail(l10n.couldNotGenerateAnimationData);
        return;
      }
    } else {
      generatedData = await _messagePayload();
      if (generatedData == null || generatedData.isEmpty) {
        fail(l10n.pleaseEnterMessage);
        return;
      }
    }

    try {
      bool connected = false;
      const int maxAttempts = 40;
      for (int attempt = 0; attempt < maxAttempts; attempt++) {
        if (cancellation.isCancelled) return;
        connected = await usbProvider.connectHid(silent: true);
        if (connected) break;
        if (attempt < maxAttempts - 1) {
          await Future.delayed(const Duration(milliseconds: 300));
        }
      }

      if (!connected) {
        fail(l10n.noUsbBadgeFound);
        return;
      }

      final success = await usbProvider.writeBytes(
        generatedData,
        silent: true,
        isCancelled: () => cancellation.isCancelled,
        onProgress: (progress) => dialogController.update(
          BleDialogStatus.transferring,
          l10n.transferring,
          newProgress: progress,
        ),
      );
      if (cancellation.isCancelled) return;
      if (success) {
        dialogController.update(
            BleDialogStatus.success, l10n.transferSucceeded);
      } else {
        fail(l10n.usbTransferFailed);
      }
    } catch (e) {
      debugPrint("Error USB: $e");
      fail(l10n.usbTransferError);
    }
  }
}
