import 'dart:async';

import 'package:badgemagic/models/badge_draft.dart';
import 'package:badgemagic/models/speed.dart';
import 'package:badgemagic/others/badge_naming.dart';
import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/others/image_utils.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/saved_badge_provider.dart';
import 'package:badgemagic/providers/speed_dial_provider.dart';
import 'package:badgemagic/storage/badge_loader_helper.dart';
import 'package:badgemagic/storage/badge_text_storage.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The badge that is open in the editor.
///
/// Keeps the unsaved edits of every badge while another one is open, and
/// notifies its listeners only when something about the badge changes, not for
/// every frame of the preview.
class EditorSession extends ChangeNotifier {
  static const _textKey = 'badge_text';
  static const _speedKey = 'badge_speed';
  static const _transitionKey = 'badge_transition';
  static const _effectsKey = 'badge_effects';
  static const _effectNames = {0: 'invert', 1: 'flash', 2: 'marquee'};
  static const int _invert = 0;
  static const int _flash = 1;
  static const int _marquee = 2;
  static const int _splitting = 5;

  final InlineImageProvider images;
  final AnimationBadgeProvider preview;
  final SpeedDialProvider speedProvider;

  final Converters _converters = Converters();
  final ImageUtils _imageUtils = ImageUtils();
  final SavedBadgeProvider _store = SavedBadgeProvider();
  late final FileHelper _files = FileHelper();

  /// Unsaved edits by file name. The badge without a file has the key null.
  final Map<String?, BadgeDraft> _edits = {};

  String? _filename;

  /// How the open badge looks on disk.
  BadgeDraft _saved = const BadgeDraft();

  /// The message that waits while an animation is selected.
  BadgeDraft? _message;

  /// The pixels of a badge whose text is unknown because it was imported.
  List<String>? _importedPixels;

  /// The screens of a splitting message, while only one of them is in use.
  List<String>? _screens;
  int _activeScreen = 0;

  bool _showsAnimations = false;
  String? _gif;
  String _previousText = '';
  BadgeDraft _current = const BadgeDraft();
  bool _applying = false;
  int _openRequest = 0;
  Timer? _persistTimer;

  EditorSession({
    required this.images,
    required this.preview,
    required this.speedProvider,
  }) {
    _previousText = text.text;
    text.addListener(_onTextChanged);
    preview.addListener(_onChanged);
    speedProvider.addListener(_onChanged);
  }

  TextEditingController get text => images.getController();

  /// The file of the open badge, or null for a badge that was never saved.
  String? get filename => _filename;

  String? get name =>
      _filename == null ? null : FileHelper.badgeName(_filename!);

  BadgeDraft get draft => _current;

  bool get showsAnimations => _showsAnimations;

  /// Whether the open badge was imported and still shows its original pixels.
  bool get isImported =>
      _importedPixels != null && _messageDraft.text.trim().isEmpty;

  bool get hasContent => _messageDraft.text.trim().isNotEmpty || isImported;

  bool get hasUnsavedChanges => _filename == null
      ? _messageDraft.text.trim().isNotEmpty
      : _messageDraft != _saved;

  /// The badge without a possibly selected animation, which can't be saved.
  BadgeDraft get _messageDraft => _message ?? _current;

  BadgeDraft _read() => BadgeDraft(
        text: text.text,
        speed: speedProvider.getOuterValue(),
        mode: _gif != null ? 0 : preview.getAnimationIndex() ?? 0,
        effects: {
          for (final entry in effectMap.entries)
            if (preview.isEffectActive(entry.value)) entry.key
        },
        gif: _gif,
      );

  void _onChanged() {
    if (_applying) return;
    final now = _read();
    if (now == _current) return;
    _current = now;
    if (_filename == null) _persistSoon();
    notifyListeners();
  }

  void _onTextChanged() {
    if (_applying || text.text == _previousText) return;
    _applying = true;
    _removeBrokenPlaceholder();
    _previousText = text.text;
    if (_current.isAnimation && text.text.isNotEmpty) {
      _gif = null;
      preview.setAnimationMode(animationMap[0]);
      _showsAnimations = false;
      _message = null;
    }
    _render();
    _applying = false;
    _onChanged();
  }

  /// Deletes a whole clipart placeholder when a part of it was deleted.
  void _removeBrokenPlaceholder() {
    if (_previousText.length <= text.text.length) return;
    final cursor = text.selection.baseOffset;
    for (final match in RegExp(r'<<\d+>>').allMatches(_previousText)) {
      if (cursor > match.start && cursor < match.end) {
        text.value = TextEditingValue(
          text: _previousText.replaceRange(match.start, match.end, ''),
          selection: TextSelection.collapsed(offset: match.start),
        );
        return;
      }
    }
  }

  /// Shows the message in the preview. Call after changing the font, too.
  void refreshPreview() => _render();

  void _render() {
    if (_gif != null) return;
    if (text.text.isEmpty) {
      // The built-in animations draw themselves on an empty grid.
      final pixels = preview.isSpecialAnimationSelected()
          ? ''
          : _importedPixels?.join() ?? '';
      preview.setNewGrid(pixels.isEmpty
          ? List.generate(11, (_) => List.filled(44, false))
          : hexStringToBool(pixels));
      preview.resumeAnimation();
      return;
    }
    preview.badgeAnimation(
        text.text, _converters, preview.isEffectActive(effectMap[_invert]));
  }

  Future<void> _apply(BadgeDraft draft) async {
    final frames = draft.gif == null ? null : await _loadGif(draft.gif!);
    _applying = true;
    _gif = frames == null ? null : draft.gif;
    text.value = TextEditingValue(
      text: draft.text,
      selection: TextSelection.collapsed(offset: draft.text.length),
    );
    _previousText = draft.text;
    for (final entry in effectMap.entries) {
      draft.effects.contains(entry.key)
          ? preview.addEffect(entry.value)
          : preview.removeEffect(entry.value);
    }
    if (frames != null) {
      preview.playGif(frames);
    } else {
      preview.setAnimationMode(animationMap[draft.mode]);
    }
    speedProvider.setDialValue(draft.speed);
    _render();
    _applying = false;
    _current = _read();
    if (_filename == null) _persistSoon();
    notifyListeners();
  }

  // Message settings

  void setSpeed(int speed) => speedProvider.setDialValue(speed);

  void toggleEffect(int effect) {
    preview.isEffectActive(effectMap[effect])
        ? preview.removeEffect(effectMap[effect])
        : preview.addEffect(effectMap[effect]);
    if (effect == _invert) _render();
  }

  void selectMotion(int mode) {
    if (mode == _current.mode) return;
    if (_current.mode == _splitting) {
      // Other motions show a single screen, so keep the rest for later.
      _screens = text.text.split('|');
      _activeScreen = _screenAtCursor();
      text.text = _screens![_activeScreen];
    } else if (mode == _splitting && _screens != null) {
      _screens![_activeScreen] = text.text;
      text.text = _screens!.join('|');
      _screens = null;
    }
    preview.setAnimationMode(animationMap[mode]);
  }

  int _screenAtCursor() {
    final cursor =
        text.selection.isValid ? text.selection.baseOffset : text.text.length;
    return '|'.allMatches(text.text.substring(0, cursor)).length;
  }

  Future<void> addClipart(Object key) async {
    await showMessage();
    images.insertInlineImage(key);
  }

  // Animations

  void showAnimations() {
    if (_showsAnimations) return;
    _showsAnimations = true;
    notifyListeners();
  }

  /// Leaves the animations and brings back the message they replaced.
  Future<void> showMessage() async {
    // A badge can also be an animation from the start, without a message.
    final message = _message ?? (_current.isAnimation ? _current : null);
    _message = null;
    if (!_showsAnimations && message == null) return;
    _showsAnimations = false;
    if (message == null) {
      notifyListeners();
    } else {
      // The speed is shared, so keep the one chosen for the animation.
      await _apply(BadgeDraft(
        text: message.text,
        speed: _current.speed,
        mode: message.isAnimation ? 0 : message.mode,
        effects: message.effects,
      ));
    }
  }

  Future<void> selectAnimation({int mode = 0, String? gif}) {
    if (!_current.isAnimation) _message = _current;
    return _apply(BadgeDraft(speed: _current.speed, mode: mode, gif: gif));
  }

  Future<List<List<List<bool>>>?> _loadGif(String path) async {
    try {
      final bytes = await rootBundle.load(path);
      final frames =
          _imageUtils.decodeGifFramesToBool(bytes.buffer.asUint8List());
      return frames.isEmpty ? null : frames;
    } catch (e) {
      logger.e('Failed to load GIF $path: $e');
      return null;
    }
  }

  // Opening and saving

  void _keepEdits() {
    if (_filename == null) _persist(_messageDraft);
    if (hasUnsavedChanges) {
      _edits[_filename] = _messageDraft;
    } else {
      _edits.remove(_filename);
    }
  }

  Future<void> _open(String? filename, BadgeDraft saved, BadgeDraft draft,
      [List<String>? importedPixels]) {
    _filename = filename;
    _saved = saved;
    _importedPixels = importedPixels;
    _message = null;
    _screens = null;
    _showsAnimations = draft.isAnimation;
    return _apply(draft);
  }

  /// Opens a saved badge and returns whether that worked.
  Future<bool> openBadge(String filename) async {
    if (filename == _filename) return true;
    final request = ++_openRequest;
    try {
      final (savedText, data, json) =
          await BadgeLoaderHelper.loadBadgeDataAndText(filename);
      final hasText =
          (await BadgeTextStorage.getOriginalText(filename)).isNotEmpty;
      // A badge that was tapped later wins.
      if (request != _openRequest) return true;

      final message = data.messages.first;
      final saved = BadgeDraft(
        text: hasText ? savedText : '',
        speed: Speed.getIntValue(message.speed),
        mode: BadgeLoaderHelper.parseAnimationMode(message.mode),
        effects: {
          if (json?['messages']?[0]?['invert'] == true) _invert,
          if (message.flash) _flash,
          if (message.marquee) _marquee,
        },
      );
      _keepEdits();
      await _open(filename, saved, _edits[filename] ?? saved,
          hasText ? null : message.text);
      return true;
    } catch (e, stackTrace) {
      logger.e('Failed to open $filename', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  /// Opens the badge that was not saved yet, or an empty one if it is already
  /// open. Returns the message that was cleared, if any.
  Future<BadgeDraft?> newBadge() async {
    _openRequest++;
    if (_filename != null) {
      _keepEdits();
      await _open(null, const BadgeDraft(), _edits[null] ?? const BadgeDraft());
      return null;
    }
    final cleared = hasUnsavedChanges ? _messageDraft : null;
    await _open(null, const BadgeDraft(), const BadgeDraft());
    return cleared;
  }

  /// Brings back a message that [newBadge] cleared.
  Future<void> restoreNewBadge(BadgeDraft draft) async {
    if (_filename != null) _keepEdits();
    await _open(null, const BadgeDraft(), draft);
  }

  /// Saves the open badge and returns its name, or null if that failed.
  ///
  /// A badge that was never saved is named after its message, or gets
  /// [fallbackName] if it only has cliparts.
  Future<String?> save({required String fallbackName}) async {
    final draft = _messageDraft;
    if (!hasContent) return null;
    final isNew = _filename == null;
    final name = this.name ??
        await _files.uniqueBadgeName(
            suggestBadgeName(draft.text, fallback: fallbackName));

    final file = '$name.json';
    final ok = isImported
        ? await _files.saveBadgeData(_files.jsonToData(importedBadge!), name,
            draft.effects.contains(_invert))
        : await _store.saveBadgeData(
            name,
            draft.text,
            draft.effects.contains(_flash),
            draft.effects.contains(_marquee),
            draft.effects.contains(_invert),
            draft.speed,
            draft.mode,
          );
    if (!ok) return null;

    _edits.remove(isNew ? null : file);
    if (!isImported) _importedPixels = null;
    _filename = file;
    _saved = draft;
    if (isNew) await _persist(const BadgeDraft());
    images.notify();
    notifyListeners();
    return name;
  }

  /// The badge to transfer or save while [isImported] is true: its original
  /// pixels with the settings chosen in the editor.
  Map<String, dynamic>? get importedBadge {
    if (!isImported) return null;
    final draft = _messageDraft;
    return {
      'messages': [
        {
          'text': _importedPixels,
          'flash': draft.effects.contains(_flash),
          'marquee': draft.effects.contains(_marquee),
          'invert': draft.effects.contains(_invert),
          'speed': speedMap[draft.speed]!.hexValue,
          'mode': modeValueMap[draft.mode]!.hexValue,
        }
      ],
    };
  }

  /// Follows a badge that was renamed elsewhere.
  void renamed(String oldFilename, String newFilename) {
    final edits = _edits.remove(oldFilename);
    if (edits != null) _edits[newFilename] = edits;
    if (_filename != oldFilename) return;
    _filename = newFilename;
    notifyListeners();
  }

  /// Follows a badge that was deleted elsewhere. If it is open, the editor
  /// moves on to the badge that was not saved yet.
  Future<void> deleted(String filename) async {
    _edits.remove(filename);
    if (_filename != filename) return;
    await _open(null, const BadgeDraft(), _edits[null] ?? const BadgeDraft());
  }

  // Remembering the badge that was not saved yet

  /// Loads the unsaved badge from the last time the app was used.
  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final effects = prefs.getStringList(_effectsKey) ?? const [];
    final mode = prefs.getInt(_transitionKey) ?? 0;
    await _open(
      null,
      const BadgeDraft(),
      BadgeDraft(
        text: prefs.getString(_textKey) ?? '',
        speed: (prefs.getInt(_speedKey) ?? BadgeDraft.minSpeed)
            .clamp(BadgeDraft.minSpeed, BadgeDraft.maxSpeed),
        mode: animationMap.containsKey(mode) ? mode : 0,
        effects: {
          for (final entry in _effectNames.entries)
            if (effects.contains(entry.value)) entry.key
        },
      ),
    );
  }

  void _persistSoon() {
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(milliseconds: 500), () {
      if (_filename == null) _persist(_messageDraft);
    });
  }

  Future<void> _persist(BadgeDraft draft) async {
    _persistTimer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_textKey, draft.text);
    await prefs.setInt(_speedKey, draft.speed);
    await prefs.setInt(_transitionKey, draft.gif == null ? draft.mode : 0);
    await prefs.setStringList(_effectsKey,
        [for (final effect in draft.effects) _effectNames[effect]!]);
  }

  @override
  void dispose() {
    _persistTimer?.cancel();
    text.removeListener(_onTextChanged);
    preview.removeListener(_onChanged);
    speedProvider.removeListener(_onChanged);
    super.dispose();
  }
}
