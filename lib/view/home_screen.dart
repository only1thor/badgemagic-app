import 'dart:async';

import 'package:badgemagic/utils/screen_orientation.dart';
import 'package:badgemagic/badge_effect/flash_effect.dart';
import 'package:badgemagic/badge_effect/invert_led_effect.dart';
import 'package:badgemagic/badge_effect/marquee_effect.dart';
import 'package:badgemagic/constants.dart';
import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/models/hardware_variant.dart';
import 'package:badgemagic/others/globals.dart';
import 'package:badgemagic/others/toast_utils.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/badge_message_provider.dart';
import 'package:badgemagic/providers/editor_session.dart';
import 'package:badgemagic/providers/firmware_update_ble.dart';
import 'package:badgemagic/providers/firmware_update_usb.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/usb_transfer_provider.dart';
import 'package:badgemagic/theme/app_colors.dart';
import 'package:badgemagic/view/widgets/animated_badge.dart';
import 'package:badgemagic/view/widgets/animation_grid.dart';
import 'package:badgemagic/view/widgets/badge_clipart_picker.dart';
import 'package:badgemagic/view/widgets/badge_text_input_field.dart';
import 'package:badgemagic/view/widgets/connected_badge_panel.dart';
import 'package:badgemagic/view/widgets/editor_transfer.dart';
import 'package:badgemagic/view/widgets/firmware_update_dialog.dart';
import 'package:badgemagic/view/widgets/motion_options.dart';
import 'package:badgemagic/view/widgets/saved_badge_strip.dart';
import 'package:badgemagic/view/widgets/speed_slider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The badge editor. Everything a badge needs is on this one screen.
class HomeScreen extends StatefulWidget {
  /// Whether the saved badges are already listed next to the editor.
  final bool hasSavedPanel;
  final VoidCallback? onSeeAllSaved;

  const HomeScreen({super.key, this.hasSavedPanel = false, this.onSeeAllSaved});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const double _maxContentWidth = 640;
  static const double _minFixedPreviewHeight = 460;
  static const String _hardwareVariantKey = 'firmware_hardware_variant';

  final BadgeMessageProvider _badgeData = BadgeMessageProvider();
  final FirmwareUpdateService _updateService = FirmwareUpdateService();
  final GlobalKey _textFieldKey = GlobalKey();

  late final EditorSession _session = context.read<EditorSession>();
  late final AnimationBadgeProvider _preview =
      context.read<AnimationBadgeProvider>();

  Timer? _directUpdateTimer;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session.addListener(_updateConnectedBadge);
    setDefaultOrientations();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
      _checkForFirmwareUpdate();
    });
  }

  Future<void> _load() async {
    final usb = context.read<UsbTransferProvider>();
    final images = context.read<InlineImageProvider>();
    // The message can only be drawn once its cliparts are loaded.
    if (!images.isCacheInitialized) await images.generateImageCache();
    if (_session.filename == null && !_session.hasContent) {
      await _session.restore();
    }

    final prefs = await SharedPreferences.getInstance();
    if (mounted && (prefs.getBool('usb_transfer_enabled') ?? false)) {
      await usb.startUsbMonitoring();
    }
  }

  Future<void> _checkForFirmwareUpdate() async {
    final prefs = await SharedPreferences.getInstance();
    final variant =
        HardwareVariantX.fromName(prefs.getString(_hardwareVariantKey));
    if (variant == null || !await autocheckFirmwareUpdates()) return;
    final update = await WchUsbIspFlasher().checkForUpdates(variant);
    final version = update?['version'] as String?;
    if (update == null || version == null) return;
    if (prefs.getBool('skip_firmware_version_$version') ?? false) return;
    if (!mounted) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => FirmwareUpdateDialog(
        releaseAssets: update['assets'] ?? [],
        service: _updateService,
        version: version,
        date: update['date'] as String? ?? '',
        downloadUrl: update['downloadUrl'] as String? ?? '',
      ),
    );
  }

  @override
  void dispose() {
    _directUpdateTimer?.cancel();
    _session.removeListener(_updateConnectedBadge);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _session.refreshPreview();
        _preview.resumeAnimation();
      case AppLifecycleState.inactive || AppLifecycleState.paused:
        _preview.stopAnimation();
      case AppLifecycleState.detached || AppLifecycleState.hidden:
        break;
    }
  }

  /// Sends changes straight to a badge that stayed connected.
  void _updateConnectedBadge() {
    if (!_preview.isNgConnected || _preview.isStreaming) return;
    _directUpdateTimer?.cancel();
    _directUpdateTimer = Timer(const Duration(milliseconds: 500), () {
      if (_session.draft.isAnimation || _session.draft.text.isEmpty) return;
      _preview.sendDirectLegacyUpdate(
        text: _session.draft.text,
        badgeData: _badgeData,
        flash: _preview.isEffectActive(FlashEffect()),
        marquee: _preview.isEffectActive(MarqueeEffect()),
        invert: _preview.isEffectActive(InvertLEDEffect()),
        speed: _session.draft.speed,
      );
    });
  }

  Future<void> _newBadge() async {
    final cleared = await _session.newBadge();
    if (cleared == null || !mounted) return;
    final l10n = context.l10n;
    showUndoSnackBar(context,
        message: l10n.messageCleared,
        onUndo: () => _session.restoreNewBadge(cleared));
  }

  Future<void> _openBadge(String filename) async {
    final opened = await _session.openBadge(filename);
    if (!opened && mounted) {
      ToastUtils().showToast(context.l10n.failedToLoadBadgeData);
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final l10n = context.l10n;
    if (!_session.hasContent) {
      ToastUtils().showToast(l10n.pleaseEnterMessage);
      return;
    }
    _isSaving = true;
    try {
      final name = await _session.save(fallbackName: l10n.badge);
      ToastUtils().showToast(
          name == null ? l10n.couldNotSaveBadge : l10n.savedAs(name));
    } finally {
      _isSaving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<EditorSession>();
    // In low windows the preview scrolls along to leave room for the settings.
    final isShort = MediaQuery.sizeOf(context).height < _minFixedPreviewHeight;
    final header = _BadgeHeader(
      session: session,
      onNew: widget.hasSavedPanel ? _newBadge : null,
    );
    return Scaffold(
      key: const Key(homeScreenTitleKey),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: Column(
              children: [
                if (!isShort) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: header,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: AnimationBadge(),
                  ),
                ],
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (isShort) ...[header, const AnimationBadge()],
                        ..._sections(session),
                      ],
                    ),
                  ),
                ),
                _ActionBar(
                  canSave: !session.draft.isAnimation,
                  onSave: _save,
                  onTransfer: () => EditorTransfer(
                    context: context,
                    session: _session,
                    badgeData: _badgeData,
                  ).start(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _sections(EditorSession session) {
    const gap = SizedBox(height: 16);
    final l10n = context.l10n;
    final isConnected =
        context.select((AnimationBadgeProvider p) => p.isNgConnected);
    return [
      if (isConnected) ...[const ConnectedBadgePanel(), gap],
      if (!widget.hasSavedPanel) ...[
        SavedBadgeStrip(
          openFilename: session.filename,
          onNew: _newBadge,
          onOpen: _openBadge,
          onSeeAll: () => widget.onSeeAllSaved?.call(),
        ),
        gap,
      ],
      SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: false,
            icon: const Icon(Icons.text_fields),
            label: Text(l10n.message),
          ),
          ButtonSegment(
            value: true,
            icon: const Icon(Icons.movie_outlined),
            label: Text(l10n.animation),
          ),
        ],
        selected: {session.showsAnimations},
        onSelectionChanged: (selection) => selection.first
            ? _session.showAnimations()
            : _session.showMessage(),
      ),
      gap,
      if (!session.showsAnimations) ...[
        BadgeTextInputField(
          key: _textFieldKey,
          controller: _session.text,
          hintText:
              session.isImported ? l10n.importedBadgeHint : l10n.messageHint,
          onPrefixTap: () => showBadgeClipartPicker(
            context,
            anchorKey: _textFieldKey,
          ),
          onFontChanged: _session.refreshPreview,
        ),
        gap,
      ],
      SpeedSlider(speed: session.draft.speed, onChanged: _session.setSpeed),
      gap,
      if (session.showsAnimations)
        AnimationGrid(
          draft: session.draft,
          onSelected: _session.selectAnimation,
        )
      else ...[
        MotionOptions(
          selected: session.draft.mode,
          onSelected: _session.selectMotion,
        ),
        gap,
        EffectOptions(
          selected: session.draft.effects,
          onToggled: _session.toggleEffect,
        ),
      ],
    ];
  }
}

/// Which badge is open, and whether it has changes that were not saved.
class _BadgeHeader extends StatelessWidget {
  final EditorSession session;
  final VoidCallback? onNew;

  const _BadgeHeader({required this.session, this.onNew});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: Text(
              session.name ?? l10n.newBadge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
          ),
          if (session.hasUnsavedChanges)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 12),
              child: Text(
                l10n.unsavedChanges,
                style: TextStyle(fontSize: 13, color: colors.textMuted),
              ),
            ),
          if (onNew != null)
            TextButton.icon(
              onPressed: onNew,
              icon: const Icon(Icons.add),
              label: Text(l10n.newBadge),
            ),
        ],
      ),
    );
  }
}

/// Save and Transfer, which stay in place while the settings scroll.
class _ActionBar extends StatelessWidget {
  final bool canSave;
  final VoidCallback onSave;
  final VoidCallback onTransfer;

  const _ActionBar({
    required this.canSave,
    required this.onSave,
    required this.onTransfer,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.colors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: [
            if (canSave) ...[
              Expanded(
                child:
                    OutlinedButton(onPressed: onSave, child: Text(l10n.save)),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: onTransfer,
                icon: const Icon(Icons.send_to_mobile),
                label: Text(l10n.transferToBadge),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
