import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/providers/draw_badge_provider.dart';
import 'package:badgemagic/view/widgets/motion_options.dart';
import 'package:material_ui/material_ui.dart';

class DrawShapeOptionsBar extends StatelessWidget {
  final DrawShape selectedShape;
  final ValueChanged<DrawShape> onSelect;

  const DrawShapeOptionsBar({
    super.key,
    required this.selectedShape,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        spacing: 8,
        children: [
          for (final (shape, icon, label) in [
            (DrawShape.freehand, Icons.gesture, l10n.free),
            (DrawShape.square, Icons.crop_square, l10n.square),
            (DrawShape.rectangle, Icons.rectangle_outlined, l10n.rectangle),
            (DrawShape.circle, Icons.circle_outlined, l10n.circle),
            (DrawShape.triangle, Icons.change_history, l10n.triangle),
          ])
            OptionChip(
              label: label,
              icon: icon,
              selected: shape == selectedShape,
              onSelected: () => onSelect(shape),
            ),
        ],
      ),
    );
  }
}
