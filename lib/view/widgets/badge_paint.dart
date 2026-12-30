import 'dart:math' as math;

import 'package:badgemagic/theme/app_radius.dart';
import 'package:badgemagic/theme/color.dart';
import 'package:badgemagic/utils/badge_utils.dart';
import 'package:material_ui/material_ui.dart';

class BadgePaint extends CustomPainter {
  BadgeUtils badgeUtils = BadgeUtils();
  final List<List<bool>> grid;

  /// Marks these columns, from the first to the last, as part of a drawing.
  final (int, int)? bounds;

  BadgePaint({required this.grid, this.bounds});

  bool _isInBounds(int col) =>
      bounds != null && col >= bounds!.$1 && col <= bounds!.$2;

  @override
  void paint(Canvas canvas, Size size) {
    MapEntry<double, double> badgeOffsetBackground =
        badgeUtils.getBadgeOffsetBackground(size);
    double offsetHeightBadgeBackground = badgeOffsetBackground.key;
    double offsetWidthBadgeBackground = badgeOffsetBackground.value;

    MapEntry<double, double> badgeSize = badgeUtils.getBadgeSize(
        offsetHeightBadgeBackground, offsetWidthBadgeBackground, size);
    double badgeHeight = badgeSize.key;
    double badgeWidth = badgeSize.value;

    final Paint rectPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = colorBadge
      ..strokeWidth = 2.0;

    final RRect gridRect = RRect.fromLTRBR(
      offsetWidthBadgeBackground,
      offsetHeightBadgeBackground,
      offsetWidthBadgeBackground + badgeWidth,
      offsetHeightBadgeBackground + badgeHeight,
      const Radius.circular(AppRadius.medium),
    );

    canvas.drawRRect(gridRect, rectPaint);
    // Keeps the edge of the badge visible on a dark screen.
    canvas.drawRRect(
      gridRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = colorBadgeEdge,
    );

    var cellSize = badgeWidth / grid[0].length;

    MapEntry<double, double> cellStartCoordinate =
        badgeUtils.getCellStartCoordinate(offsetWidthBadgeBackground,
            offsetHeightBadgeBackground, badgeWidth, badgeHeight);
    double cellStartX = cellStartCoordinate.key;
    double cellStartY = cellStartCoordinate.value;
    for (int row = 0; row < grid.length; row++) {
      for (int col = 0; col < grid[row].length; col++) {
        var cellStartRow = cellStartY + row * cellSize;
        var cellStartCol = cellStartX + col * (cellSize * 0.93);

        final Paint paint = Paint()
          ..color = grid[row][col]
              ? colorLed
              : _isInBounds(col)
                  ? colorLedMarked
                  : colorLedOff
          ..style = PaintingStyle.fill;

        final Rect cellRect = Rect.fromLTWH(
          cellStartCol,
          cellStartRow,
          cellSize / 2.5,
          cellSize,
        );

        canvas.save();
        canvas.translate(
          cellRect.left + (cellRect.width / 2),
          cellRect.top + (cellRect.height / 2),
        );
        canvas.rotate(math.pi / 4);
        canvas.translate(
          -(cellRect.left + (cellRect.width / 2)),
          -(cellRect.top + (cellRect.height / 2)),
        );

        canvas.drawRect(cellRect, paint);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return true;
  }
}
