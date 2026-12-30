// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:badgemagic/utils/screen_orientation.dart';
import 'package:badgemagic/constants.dart';
import 'package:badgemagic/main.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog.dart';
import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/providers/theme_provider.dart';
import 'package:badgemagic/theme/app_colors.dart';
import 'package:badgemagic/view/about_us_screen.dart';
import 'package:badgemagic/view/widgets/common_scaffold_widget.dart';
import 'package:badgemagic/view/widgets/setting_option.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:get_it/get_it.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_ble/universal_ble.dart';
import 'package:url_launcher/url_launcher.dart';

import '../communication/connect_state.dart';
import '../models/hardware_variant.dart';
import '../others/byte_array_utils.dart';
import '../others/globals.dart';
import '../others/localization_service.dart';
import '../others/toast_utils.dart';
import '../providers/badge_scan_provider.dart';
import '../providers/firmware_update_usb.dart';
import '../providers/firmware_update_ble.dart';
import '../providers/usb_transfer_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  SettingsScreenState createState() => SettingsScreenState();
}

class SettingsScreenState extends State<SettingsScreen> {
  /// The names of the badges to connect to, once they are loaded. The last
  /// ones can still be empty, which the provider doesn't store.
  List<TextEditingController>? _nameControllers;
  bool autoCheck = false;
  final FirmwareUpdateService _updateService = FirmwareUpdateService();
  bool _isUsbTransferEnabled = false;
  AppLocalizations get l10n => context.l10n;
  bool _isSecureConnectionEnabled = false;
  double _flashProgress = 0.0;
  bool _foregroundTaskInitialized = false;
  bool _testerBleMode = false;
  bool _developerMode = false;

  static const _testerBleModeKey = 'tester_ble_mode';
  static const _developerModeKey = 'developer_mode';

  final WchUsbIspFlasher _flasher = WchUsbIspFlasher();

  bool _isCheckingUpdate = false;
  Map<String, dynamic>? _availableUpdate;
  String? _updateStatusMessage;

  bool _isFlashingFirmware = false;
  bool viaUSB = true;
  bool viaBLE = true;
  String _flashStatusText = '';

  HardwareVariant? _selectedHardwareVariant;

  static const _hardwareVariantKey = 'firmware_hardware_variant';

  @override
  void initState() {
    super.initState();
    _setOrientation();
    _loadSecureConnectionSetting();
    _loadUsbSetting();
    _loadDeveloperSettings();
    _loadHardwareVariant();
    initAutocheckFirmwareUpdate();
    _initForegroundTask();
  }

  void _initForegroundTask() {
    if (_foregroundTaskInitialized ||
        Platform.isLinux ||
        Platform.isMacOS ||
        Platform.isWindows) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'ota_update_channel',
        channelName: 'Firmware update',
        channelDescription: 'Badge firmware update in progress',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        autoRunOnBoot: false,
        allowWakeLock: true,
        allowWifiLock: false,
      ),
    );
    _foregroundTaskInitialized = true;
  }

  Future<void> _loadHardwareVariant() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _selectedHardwareVariant =
          HardwareVariantX.fromName(prefs.getString(_hardwareVariantKey));
    });
  }

  Future<void> _saveHardwareVariant(HardwareVariant variant) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_hardwareVariantKey, variant.name);
  }

  void initAutocheckFirmwareUpdate() async {
    bool checkResult = await autocheckFirmwareUpdates();
    if (mounted) {
      setState(() {
        autoCheck = checkResult;
      });
    }
  }

  void _setOrientation() {
    setDefaultOrientations();
  }

  Future<void> _loadSecureConnectionSetting() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _isSecureConnectionEnabled =
          prefs.getBool('secure_connection_pin') ?? false;
    });
  }

  Future<void> _loadUsbSetting() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _isUsbTransferEnabled = prefs.getBool('usb_transfer_enabled') ?? false;
    });
  }

  Future<void> _loadDeveloperSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _testerBleMode = prefs.getBool(_testerBleModeKey) ?? false;
      _developerMode = prefs.getBool(_developerModeKey) ?? false;
      if (!_testerBleMode) {
        viaBLE = false;
      }
    });
  }

  Future<void> _saveUsbSetting(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('usb_transfer_enabled', value);
  }

  Future<void> _saveTesterBleMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_testerBleModeKey, value);
  }

  Future<void> _saveDeveloperMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_developerModeKey, value);
  }

  Future<void> _handleManualUpdateCheck() async {
    if (_selectedHardwareVariant == null) {
      _showSelectBadgeDialog();
      return;
    }

    setState(() {
      _isCheckingUpdate = true;
      _updateStatusMessage = null;
      _availableUpdate = null;
    });

    final updateInfo =
        await _flasher.checkForUpdates(_selectedHardwareVariant!);

    if (mounted) {
      setState(() {
        _isCheckingUpdate = false;
        if (updateInfo != null) {
          _availableUpdate = updateInfo;
          viaUSB = (Platform.isAndroid || Platform.isLinux) &&
              (_availableUpdate!['hasUsbFirmware'] == true);
          // COMMENT THIS LINE TO TEST HARDCODED FIRMWARE ^._.^
          if (!_testerBleMode) {
            viaBLE = _availableUpdate!['hasOtaFirmware'] == true;
          }
        } else {
          _updateStatusMessage = l10n.alreadyUpdatedStatusMessage;
        }
      });
    }
  }

  void _showSelectBadgeDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Select your badge"),
        content: const Text(
            "Please select your badge model before checking for firmware updates."),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
        ],
      ),
    );
  }

  Future<void> _handleStartUsbFirmwareUpdate() async {
    if (_availableUpdate == null) return;
    setState(() {
      viaUSB = true;
    });
    await _showFlashInstructionsDialog();
  }

  Future<void> _showFlashInstructionsDialog() async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.integration_instructions_outlined,
                  color: context.colors.accent),
              const SizedBox(width: 8),
              Expanded(child: Text(l10n.flashUsbConfirmationTitle)),
            ],
          ),
          content: SingleChildScrollView(
            child: ListBody(
              children: <Widget>[
                Text(l10n.flashUsbInstructions),
                const SizedBox(height: 16),
                Text(
                  l10n.batteryDesolderedWarning,
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: context.colors.accent),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () async {
                    final url = Uri.parse(
                        'https://github.com/fossasia/badgemagic-firmware');
                    if (await canLaunchUrl(url)) {
                      await launchUrl(url);
                    }
                  },
                  child: Text(
                    l10n.batteryDesolderedLink,
                    style: TextStyle(
                      color: context.colors.accent,
                      decoration: TextDecoration.underline,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: Text(l10n.doneButton),
              onPressed: () {
                Navigator.of(context).pop();
                _performUsbFirmwareUpdate();
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _performUsbFirmwareUpdate() async {
    setState(() {
      _isFlashingFirmware = true;
      _flashStatusText = l10n.firmwareDownloadProgress;
    });

    try {
      final String downloadUrl = _availableUpdate!['downloadUrl'];
      final Uint8List firmwareData =
          await _flasher.downloadFirmwareBinary(downloadUrl);

      if (mounted) {
        setState(() {
          _flashStatusText = l10n.writingOnUsbIsp;
        });
      }

      if (Platform.isAndroid) {
        await _flasher.flashMergedBinary(
          firmwareData: firmwareData,
          onProgress: (progress) {
            if (mounted) {
              setState(() {
                _flashStatusText =
                    l10n.flashUsbProgress((progress * 100).toStringAsFixed(0));
              });
            }
          },
        );
      } else if (Platform.isLinux) {
        await _flasher.flashMergedBinaryLinux(
            firmwareData: firmwareData,
            onProgress: (progress) {
              if (mounted) {
                setState(() {
                  _flashStatusText = l10n
                      .flashUsbProgress((progress * 100).toStringAsFixed(0));
                });
              }
            });
      }

      if (mounted) {
        setState(() => _availableUpdate = null);
      }
    } catch (e) {
      logger.e('Flash USB error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isFlashingFirmware = false;
          _flashStatusText = '';
        });
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _nameControllers ?? const []) {
      controller.dispose();
    }
    super.dispose();
  }

  void _saveBadgeNames() => context
      .read<BadgeScanProvider>()
      .setBadgeNames([for (final c in _nameControllers!) c.text]);

  void _setLanguage(String code) {
    final locale = Locale(code);
    appLocale.value = locale;
    GetIt.instance.get<LocalizationService>().saveLocale(locale);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scan = context.watch<BadgeScanProvider>();
    if (!scan.isLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    _nameControllers ??= [
      for (final name in scan.badgeNames) TextEditingController(text: name)
    ];

    return CommonScaffold(
      title: l10n.settings,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            children: [
              _buildAppearance(),
              _buildSending(scan),
              _buildFirmware(),
              _buildHelp(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppearance() {
    final l10n = context.l10n;
    final theme = context.watch<ThemeProvider>();
    return SettingsGroup(
      title: l10n.appearance,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.theme),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                      value: ThemeMode.system, label: Text(l10n.themeSystem)),
                  ButtonSegment(
                      value: ThemeMode.light, label: Text(l10n.themeLight)),
                  ButtonSegment(
                      value: ThemeMode.dark, label: Text(l10n.themeDark)),
                ],
                selected: {theme.mode},
                onSelectionChanged: (selection) =>
                    theme.setMode(selection.first),
              ),
              const SizedBox(height: 16),
              Text(l10n.language),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: Localizations.localeOf(context).languageCode,
                items: [
                  for (final (code, name) in [
                    ('en', l10n.english),
                    ('hi', l10n.hindi),
                    ('it', l10n.italian),
                    ('ru', l10n.russian),
                    ('bn', l10n.bengali),
                  ])
                    DropdownMenuItem(value: code, child: Text(name)),
                ],
                onChanged: (code) {
                  if (code != null) _setLanguage(code);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSending(BadgeScanProvider scan) {
    final l10n = context.l10n;
    return SettingsGroup(
      title: l10n.sending,
      children: [
        SwitchSetting(
          title: l10n.requestPinBeforeSending,
          subtitle: l10n.secureConnectionDescription,
          icon: Icons.lock_outline,
          value: _isSecureConnectionEnabled,
          onChanged: (value) async {
            setState(() => _isSecureConnectionEnabled = value);
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('secure_connection_pin', value);
          },
        ),
        SwitchSetting(
          title: l10n.enableBadheStreaming,
          subtitle: l10n.enableBadheStreamingWarning,
          icon: Icons.sensors,
          value: scan.isStreamingEnabled,
          onChanged: scan.setStreamingEnabled,
        ),
        SwitchSetting(
          title: l10n.enableUsbTransfers,
          subtitle: l10n.usbTransferDescription,
          icon: Icons.usb,
          value: _isUsbTransferEnabled,
          onChanged: (value) {
            setState(() => _isUsbTransferEnabled = value);
            _saveUsbSetting(value);
            final usbProvider = context.read<UsbTransferProvider>();
            value
                ? usbProvider.startUsbMonitoring()
                : usbProvider.stopUsbMonitoring();
          },
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Text(l10n.badgeScanMode),
        ),
        RadioGroup<BadgeScanMode>(
          groupValue: scan.mode,
          onChanged: (mode) {
            if (mode != null) scan.setMode(mode);
          },
          child: Column(
            children: [
              RadioListTile(
                value: BadgeScanMode.any,
                title: Text(l10n.connectToAnyBadge),
              ),
              RadioListTile(
                value: BadgeScanMode.specific,
                title: Text(l10n.connectToBadgesWithNames),
              ),
            ],
          ),
        ),
        if (scan.mode == BadgeScanMode.specific) _buildBadgeNames(),
      ],
    );
  }

  Widget _buildBadgeNames() {
    final l10n = context.l10n;
    final controllers = _nameControllers!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final controller in controllers)
            Padding(
              key: ObjectKey(controller),
              padding: const EdgeInsets.only(bottom: 8),
              child: TextField(
                controller: controller,
                decoration: InputDecoration(
                  hintText: l10n.badgeNameHint,
                  suffixIcon: IconButton(
                    tooltip: l10n.remove,
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      setState(() => controllers.remove(controller));
                      _saveBadgeNames();
                      WidgetsBinding.instance
                          .addPostFrameCallback((_) => controller.dispose());
                    },
                  ),
                ),
                onChanged: (_) => _saveBadgeNames(),
              ),
            ),
          TextButton.icon(
            onPressed: () =>
                setState(() => controllers.add(TextEditingController())),
            icon: const Icon(Icons.add),
            label: Text(l10n.addMore),
          ),
        ],
      ),
    );
  }

  Widget _buildHelp() {
    final l10n = context.l10n;

    Widget link(IconData icon, String title, String url) => ListTile(
          leading: Icon(icon),
          title: Text(title),
          trailing: const Icon(Icons.open_in_new, size: 18),
          onTap: () => openUrl(url),
        );

    return SettingsGroup(
      title: l10n.helpAndAbout,
      children: [
        link(Icons.bug_report_outlined, l10n.feedbackBugReports,
            'https://github.com/fossasia/badgemagic-app/issues'),
        link(Icons.shopping_cart_outlined, l10n.buyBadge,
            'https://badgemagic.fossasia.org/shop/'),
        ListTile(
          leading: const Icon(Icons.share),
          title: Text(l10n.shareApp),
          onTap: () =>
              SharePlus.instance.share(ShareParams(text: l10n.shareAppText)),
        ),
        link(
            Icons.star_outline,
            l10n.rateUs,
            Platform.isIOS
                ? 'https://apps.apple.com/us/app/badge-magic/id6740176888?action=write-review'
                : 'https://play.google.com/store/apps/details?id=org.fossasia.badgemagic'),
        link(Icons.privacy_tip_outlined, l10n.privacyPolicy,
            'https://badgemagic.fossasia.org/privacy/'),
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: Text(l10n.aboutUs),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AboutUsScreen())),
        ),
      ],
    );
  }

  Widget _buildFirmware() {
    final l10n = context.l10n;
    return SettingsGroup(
      title: l10n.firmwareUpdate,
      children: [
        SwitchSetting(
          title: l10n.checkUpdateStartup,
          icon: Icons.update,
          value: autoCheck,
          onChanged: (value) async {
            setState(() => autoCheck = value);
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('auto_check_updates', value);
          },
        ),
        SwitchSetting(
          title: l10n.developerMode,
          subtitle: l10n.developerModeDescription,
          icon: Icons.developer_mode,
          value: _developerMode,
          onChanged: _setDeveloperMode,
        ),
        if (_developerMode) ...[
          SwitchSetting(
            title: l10n.testBleFirmwareUpdate,
            subtitle: l10n.testBleFirmwareDescription,
            icon: Icons.bug_report_outlined,
            value: _testerBleMode,
            onChanged: (value) {
              setState(() {
                _testerBleMode = value;
                viaBLE = value;
              });
              _saveTesterBleMode(value);
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<HardwareVariant>(
                  initialValue: _selectedHardwareVariant,
                  hint: const Text('Select your badge model'),
                  items: [
                    for (final variant in HardwareVariant.values)
                      DropdownMenuItem(
                          value: variant, child: Text(variant.label)),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _selectedHardwareVariant = value;
                      _availableUpdate = null;
                      _updateStatusMessage = null;
                    });
                    _saveHardwareVariant(value);
                  },
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed:
                      _isCheckingUpdate ? null : _handleManualUpdateCheck,
                  icon: _isCheckingUpdate
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh),
                  label: Text(l10n.checkFirmwareUpdateButton),
                ),
                if (_updateStatusMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _updateStatusMessage!,
                    style: TextStyle(
                        color: context.colors.textMuted, fontSize: 14),
                  ),
                ],
                if (_availableUpdate != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.colors.muted,
                      border: Border.all(color: context.colors.border),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.new_releases_sharp,
                                color: context.colors.accent),
                            const SizedBox(width: 8),
                            Text(
                              l10n.newFirmwareVersionFound,
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: context.colors.accent,
                                  fontSize: 15),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(l10n.versionLabel(_availableUpdate!['version']),
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        Text(l10n.releasedLabel(_availableUpdate!['date']),
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        if (_isFlashingFirmware) ...[
                          const SizedBox(height: 12),
                          if (viaUSB) ...[
                            const LinearProgressIndicator(
                              color: colorPrimary,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _flashStatusText,
                              style: TextStyle(
                                  fontSize: 12,
                                  color: context.colors.textMuted),
                            ),
                          ] else ...[
                            LinearProgressIndicator(
                              value: _flashProgress,
                              color: colorPrimary,
                              backgroundColor: context.colors.muted,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.flashingFirmwareProgress(
                                  (_flashProgress * 100).toStringAsFixed(0)),
                              style: TextStyle(
                                  fontSize: 12,
                                  color: context.colors.textMuted),
                            ),
                          ],
                        ] else ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if ((Platform.isAndroid || Platform.isLinux) &&
                                  viaUSB) ...[
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: colorPrimary,
                                    foregroundColor: colorOnPrimary,
                                  ),
                                  icon: const Icon(Icons.usb, size: 18),
                                  onPressed: _handleStartUsbFirmwareUpdate,
                                  label: Text(l10n.flashViaUsb),
                                ),
                              ],
                              if (viaBLE)
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: colorPrimary,
                                    foregroundColor: colorOnPrimary,
                                  ),
                                  icon: const Icon(Icons.flash_on, size: 18),
                                  onPressed: _handleStartFirmwareUpdate,
                                  label: Text(l10n.flashViaBLE),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  void _setDeveloperMode(bool value) {
    setState(() {
      _developerMode = value;
      if (value) {
        viaUSB = Platform.isAndroid || Platform.isLinux;
        viaBLE = true;
      } else if (_availableUpdate != null) {
        viaUSB = (Platform.isAndroid || Platform.isLinux) &&
            _availableUpdate!['hasUsbFirmware'] == true;
        viaBLE = _testerBleMode || _availableUpdate!['hasOtaFirmware'] == true;
      }
    });
    _saveDeveloperMode(value);
    ToastUtils().showToast(
        value ? context.l10n.developerModeOn : context.l10n.developerModeOff);
  }

  Future<void> _handleStartFirmwareUpdate() async {
    if (_availableUpdate == null) return;
    final scan = context.read<BadgeScanProvider>();
    final l10n = context.l10n;

    setState(() {
      viaUSB = false;
      viaBLE = false;
      _isFlashingFirmware = true;
      _flashProgress = 0.0;
    });

    bool isCancelled = false;
    BleDialogStatus dialogStatus = BleDialogStatus.searching;
    String dialogMessage = l10n.searchingDeviceBLE;
    void Function(void Function())? updateDialogState;

    final dialogFuture = showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          updateDialogState = setDialogState;
          return BleProgressDialog(
            status: dialogStatus,
            progress: 0.0,
            message: dialogMessage,
          );
        },
      ),
    );

    dialogFuture.then((result) {
      if (result == false) {
        isCancelled = true;
        ConnectState.stopAllBleOperations();
        if (mounted) {
          setState(() {
            _isFlashingFirmware = false;
          });
        }
      }
    });
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        await _startForegroundService();
      }

      final device = await scanForBadge(
        mode: scan.mode,
        allowedNames: scan.badgeNames,
      );

      if (isCancelled) return;

      if (device == null) {
        updateDialogState?.call(() {
          dialogStatus = BleDialogStatus.error;
          dialogMessage = l10n.noBadgesFound;
        });
        throw Exception(l10n.noBadgesFound);
      }

      updateDialogState?.call(() {
        dialogStatus = BleDialogStatus.connecting;
        dialogMessage = l10n.deviceFound;
      });

      if (isCancelled) return;

      await UniversalBle.connect(device.deviceId);

      if (isCancelled) {
        await UniversalBle.disconnect(device.deviceId);
        return;
      }

      await UniversalBle.discoverServices(
        device.deviceId,
        timeout: const Duration(seconds: 10),
      );

      if (isCancelled) {
        await UniversalBle.disconnect(device.deviceId);
        return;
      }

      if (mounted && Navigator.of(context, rootNavigator: true).canPop()) {
        Navigator.of(context, rootNavigator: true).pop(true);
      }

      await _updateService.executeFirmwareUpdate(
        deviceId: device.deviceId,
        releaseAssets: _availableUpdate!['assets'] ?? [],
        hardwareVariant: 'usb-c_4key',
        isTest: _testerBleMode,
        onProgress: (progress) {
          if (isCancelled) return;
          if (mounted) {
            setState(() => _flashProgress = progress);
          }
          if (Platform.isAndroid || Platform.isIOS) {
            final pct = (progress * 100).toInt();
            FlutterForegroundTask.updateService(
              notificationTitle: l10n.firmwareUpdate,
              notificationText: l10n.writingInProgress(pct.toString()),
            );
          }
        },
      );

      if (!isCancelled) {
        ToastUtils().showToast(l10n.firmwareUpdateSuccessShort);
        if (mounted) {
          setState(() => _availableUpdate = null);
        }
      }
    } catch (e) {
      if (!isCancelled) {
        ToastUtils().showToast("Error: $e");
      }
    } finally {
      if (mounted) {
        setState(() => _isFlashingFirmware = false);
      }
      if (Platform.isAndroid || Platform.isIOS) {
        await _stopForegroundService();
      }
    }
  }

  Future<BleDevice?> scanForBadge({
    required BadgeScanMode mode,
    required List<String> allowedNames,
  }) async {
    final completer = Completer<BleDevice?>();
    StreamSubscription<BleDevice>? subscription;
    Timer? timeoutTimer;

    final normalizedNames = allowedNames
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toList();

    Future<void> cleanup() async {
      timeoutTimer?.cancel();
      timeoutTimer = null;
      await subscription?.cancel();
      subscription = null;
      try {
        await UniversalBle.stopScan();
      } catch (_) {}
    }

    subscription = UniversalBle.scanStream.listen(
      (device) async {
        final matchesUuid = device.services.contains(serviceUuid);
        final deviceName = (device.name ?? "").trim().toLowerCase();
        final matchesName =
            mode == BadgeScanMode.any || normalizedNames.contains(deviceName);

        if (matchesUuid && matchesName) {
          await cleanup();
          if (!completer.isCompleted) {
            completer.complete(device);
          }
        }
      },
      onError: (Object error) async {
        await cleanup();
        if (!completer.isCompleted) {
          completer.completeError(error);
        }
      },
    );

    timeoutTimer = Timer(const Duration(seconds: 10), () async {
      await cleanup();
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    });

    try {
      await UniversalBle.startScan(
        scanFilter: ScanFilter(withServices: [serviceUuid]),
      );
    } catch (e) {
      await cleanup();
      if (!completer.isCompleted) {
        completer.completeError(e);
      }
      rethrow;
    }

    return completer.future;
  }

  Future<void> _startForegroundService() async {
    final notificationPermission =
        await FlutterForegroundTask.checkNotificationPermission();
    if (notificationPermission != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }

    _initForegroundTask();

    await FlutterForegroundTask.startService(
      notificationTitle: l10n.firmwareUpdate,
      notificationText: l10n.preparing,
    );
  }

  Future<void> _stopForegroundService() async {
    await FlutterForegroundTask.stopService();
  }
}
