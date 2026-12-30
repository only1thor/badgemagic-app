import 'package:badgemagic/others/clipart_image_processor.dart';

/// A drawing that can be placed between the characters of a message.
///
/// The blank columns around a drawing are not part of it. Instead, [padding]
/// tells how many blank columns to keep on each side.
class Clipart {
  static const int maxPadding = 3;

  /// The padding of the built-in cliparts, and of files that don't store one.
  static const int defaultPadding = 1;

  final List<List<int>> pixels;
  final int padding;

  Clipart({
    required List<List<int>> pixels,
    this.padding = defaultPadding,
  })  : assert(padding >= 0 && padding <= maxPadding),
        pixels = ClipartImageProcessor.trimEmptyPadding(pixels);

  /// Reads a clipart file, which is either a plain list of rows or an object
  /// that also holds the padding.
  factory Clipart.fromJson(Object? json) {
    final rows = json is Map ? json['pixels'] : json;
    final padding = json is Map ? json['padding'] : defaultPadding;
    if (padding is! int || padding < 0 || padding > maxPadding) {
      throw const FormatException('Invalid clipart padding');
    }
    if (rows is! List || rows.isEmpty) {
      throw const FormatException('Clipart without rows');
    }

    final pixels = [for (final row in rows) List<int>.from(row as List)];
    final width = pixels.first.length;
    if (width == 0 ||
        pixels.any((row) =>
            row.length != width ||
            row.any((pixel) => pixel != 0 && pixel != 1))) {
      throw const FormatException('Invalid clipart pixels');
    }
    return Clipart(pixels: pixels, padding: padding);
  }

  bool get isEmpty => pixels.isEmpty;

  /// The number of badge columns this clipart takes up.
  int get width => isEmpty ? 0 : pixels.first.length + 2 * padding;

  /// The pixels as they appear on the badge, with the padding added.
  List<List<int>> get matrix => ClipartImageProcessor.addClipartSideMargins(
        ClipartImageProcessor.normalizeClipartHeight(pixels),
        columns: padding,
      );

  /// Keeps the plain format for the default padding, so that older versions of
  /// the app can still open such files.
  Object toJson() => padding == defaultPadding
      ? pixels
      : {'pixels': pixels, 'padding': padding};
}
