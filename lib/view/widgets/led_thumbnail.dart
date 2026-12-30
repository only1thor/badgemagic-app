import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:badgemagic/theme/color.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// A still picture of the start of a saved badge.
class LedThumbnail extends StatelessWidget {
  static const int _columns = 44;
  static const int _rows = 11;

  final Map<String, dynamic> badge;

  const LedThumbnail({super.key, required this.badge});

  List<List<bool>> _pixels() {
    try {
      final pixels = (badge['messages'][0]['text'] as List).join();
      return pixels.isEmpty ? const [] : hexStringToBool(pixels);
    } catch (e) {
      logger.w('Badge without readable pixels: $e');
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: (_columns + 2) / (_rows + 2),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colorBadge,
          borderRadius: BorderRadius.circular(AppRadius.small),
        ),
        child: CustomPaint(painter: _LedPainter(_pixels())),
      ),
    );
  }
}

class _LedPainter extends CustomPainter {
  final List<List<bool>> pixels;

  const _LedPainter(this.pixels);

  @override
  void paint(Canvas canvas, Size size) {
    if (pixels.isEmpty) return;
    const columns = LedThumbnail._columns;
    final cell = size.width / (columns + 2);
    final width = pixels.first.length;
    final offset = width < columns ? (columns - width) ~/ 2 : 0;
    final paint = Paint()..color = colorLed;
    for (var row = 0; row < pixels.length; row++) {
      for (var col = 0; col < width && col < columns; col++) {
        if (!pixels[row][col]) continue;
        final center = Offset((col + offset + 1.5) * cell, (row + 1.5) * cell);
        canvas.drawCircle(center, cell * 0.45, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_LedPainter oldDelegate) =>
      !listEquals(oldDelegate.pixels, pixels);
}
