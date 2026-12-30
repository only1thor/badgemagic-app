import 'package:flutter/foundation.dart';

/// Everything a person can set for a badge in the editor.
///
/// [mode] and [effects] are keys of `animationMap` and `effectMap`.
@immutable
class BadgeDraft {
  static const int minSpeed = 1;
  static const int maxSpeed = 8;

  /// Modes from here on are built-in animations, which replace the message.
  static const int firstAnimation = 9;

  final String text;
  final int speed;
  final int mode;
  final Set<int> effects;

  /// The asset path of the preset GIF that plays instead of the message.
  final String? gif;

  const BadgeDraft({
    this.text = '',
    this.speed = minSpeed,
    this.mode = 0,
    this.effects = const {},
    this.gif,
  });

  bool get isAnimation => gif != null || mode >= firstAnimation;

  @override
  bool operator ==(Object other) =>
      other is BadgeDraft &&
      other.text == text &&
      other.speed == speed &&
      other.mode == mode &&
      other.gif == gif &&
      setEquals(other.effects, effects);

  @override
  int get hashCode =>
      Object.hash(text, speed, mode, gif, Object.hashAllUnordered(effects));
}
