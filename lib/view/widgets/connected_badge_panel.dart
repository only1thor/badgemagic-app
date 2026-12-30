import 'package:badgemagic/communication/ng_command_state.dart';
import 'package:badgemagic/constants.dart';
import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/others/toast_utils.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:badgemagic/providers/next_gen_provider.dart';
import 'package:badgemagic/theme/app_colors.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:universal_ble/universal_ble.dart';

/// Controls for a badge that stays connected after a transfer.
class ConnectedBadgePanel extends StatelessWidget {
  const ConnectedBadgePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Read the values instead of watching the provider, which notifies for
    // every frame of the preview.
    final (device, isStreaming, brightness) = context.select(
        (AnimationBadgeProvider p) =>
            (p.ngDevice, p.isStreaming, p.ngBrightness));
    if (device == null) return const SizedBox.shrink();
    final badge = context.read<AnimationBadgeProvider>();
    final canStream = context.watch<BadgeScanProvider>().isStreamingEnabled;

    Future<void> send(List<int> command, String log) async {
      try {
        final state = NgCommandState(device: device, command: command);
        if (await state.process() != null) debugPrint(log);
      } catch (e) {
        ToastUtils().showErrorToast(e.toString().replaceAll('Exception: ', ''));
      }
    }

    Future<void> disconnect({bool powerOff = false}) async {
      await badge.stopLiveStreaming();
      if (powerOff) await send(NgCommand.powerOff(), 'Power off sent');
      badge.setNgConnected(false);
      await UniversalBle.disconnect(device.deviceId);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.bluetooth_connected),
              title: Text(badge.ngDeviceName),
              subtitle: Text(l10n.connected),
              trailing: IconButton(
                tooltip: l10n.renameBadge,
                icon: const Icon(Icons.drive_file_rename_outline),
                onPressed: () =>
                    _showMoreOptionsBottomSheet(context, device, send),
              ),
            ),
            if (canStream)
              SwitchListTile(
                title: Text(l10n.liveMirroring),
                subtitle: Text(l10n.liveMirroringSubtitle),
                value: isStreaming,
                onChanged: (on) =>
                    on ? badge.startLiveStreaming() : badge.stopLiveStreaming(),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Icon(Icons.wb_sunny_outlined),
                  Expanded(
                    child: Slider(
                      value: brightness.toDouble(),
                      max: 3,
                      divisions: 3,
                      label: '${brightness + 1}',
                      semanticFormatterCallback: (value) =>
                          '${l10n.brightness} ${value.round() + 1}',
                      onChanged: (value) =>
                          badge.setNgBrightness(value.round()),
                      onChangeEnd: (value) => send(
                          NgCommand.setBrightness(value.round()),
                          'Brightness updated'),
                    ),
                  ),
                ],
              ),
            ),
            OverflowBar(
              alignment: MainAxisAlignment.spaceEvenly,
              children: [
                TextButton.icon(
                  onPressed: () => disconnect(powerOff: true),
                  icon: const Icon(Icons.power_settings_new),
                  label: Text(l10n.powerOff),
                ),
                TextButton.icon(
                  onPressed: () async {
                    await disconnect();
                    ToastUtils().showToast(l10n.disconnected);
                  },
                  icon: const Icon(Icons.bluetooth_disabled),
                  label: Text(l10n.disconnect),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showMoreOptionsBottomSheet(BuildContext context, BleDevice device,
      Future<void> Function(List<int>, String) sendCmd) {
    final l10n = context.l10n;
    final animProvider =
        Provider.of<AnimationBadgeProvider>(context, listen: false);
    final badgeScanProvider =
        Provider.of<BadgeScanProvider>(context, listen: false);
    final TextEditingController nameController =
        TextEditingController(text: animProvider.ngDeviceName);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16.r))),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
              left: 16.w,
              right: 16.w,
              top: 16.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.renameBadge,
                  style:
                      TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold)),
              SizedBox(height: 16.h),
              Text.rich(
                TextSpan(
                  text: l10n.currentName,
                  style: TextStyle(
                      fontSize: 11.sp, color: context.colors.onSurface),
                  children: [
                    TextSpan(
                      text: animProvider.ngDeviceName,
                      style: TextStyle(
                          fontSize: 11.sp,
                          color: context.colors.accent,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16.h),
              TextField(
                controller: nameController,
                maxLength: 20,
                decoration: InputDecoration(
                  labelText: l10n.renameBadge,
                ),
              ),
              SizedBox(height: 24.h),
              Center(
                child: SizedBox(
                  width: MediaQuery.of(context).size.width * 0.7,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: colorPrimary,
                        foregroundColor: colorOnPrimary,
                        padding: EdgeInsets.symmetric(vertical: 10.h),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8.r))),
                    onPressed: () async {
                      final newName = nameController.text.trim();
                      FocusScope.of(context).unfocus();

                      showDialog(
                        context: context,
                        barrierDismissible: false,
                        builder: (BuildContext dialogContext) {
                          return PopScope(
                            canPop: false,
                            child: AlertDialog(
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10.r)),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: EdgeInsets.all(4.w),
                                    child: SizedBox(
                                      width: 40.w,
                                      height: 40.w,
                                      child: CircularProgressIndicator(
                                        color: colorPrimary,
                                        strokeWidth: 3.5.w,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: 20.h),
                                  Text(
                                    l10n.savingAndRebooting,
                                    style: TextStyle(
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );

                      try {
                        if (newName.isNotEmpty &&
                            newName != animProvider.ngDeviceName) {
                          await sendCmd(
                              NgCommand.setBleName(newName), l10n.nameApplied);
                          animProvider.setNgDeviceName(newName);

                          await sendCmd(NgCommand.saveCfg(), l10n.savedToFlash);
                          await sendCmd(NgCommand.powerOff(), l10n.turnOff);
                          await UniversalBle.disconnect(device.deviceId);

                          badgeScanProvider.addBadgeName(newName);

                          animProvider.setNgConnected(false);
                        }
                      } catch (e) {
                        debugPrint("Error during save sequence: $e");
                      } finally {
                        if (context.mounted) {
                          Navigator.of(context, rootNavigator: true).pop();
                          Navigator.pop(context);
                        }
                      }
                    },
                    icon: const Icon(Icons.save),
                    label: Text(l10n.saveFlashAndReboot),
                  ),
                ),
              ),
              SizedBox(height: 24.h),
            ],
          ),
        );
      },
    );
  }
}
