import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/models/clipart.dart';
import 'package:badgemagic/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Chooses how many blank columns a drawing keeps on each side.
class ClipartPaddingBar extends StatelessWidget {
  final int padding;

  /// The resulting width of the clipart, or 0 while nothing is drawn.
  final int width;
  final ValueChanged<int> onChanged;

  const ClipartPaddingBar({
    super.key,
    required this.padding,
    required this.width,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hint = TextStyle(fontSize: 13, color: context.colors.textMuted);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 4,
        children: [
          Tooltip(
            message: l10n.paddingDescription,
            child: Text(l10n.padding,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              for (var n = 0; n <= Clipart.maxPadding; n++)
                ButtonSegment(value: n, label: Text('$n')),
            ],
            selected: {padding},
            onSelectionChanged: (selection) => onChanged(selection.first),
          ),
          Text(width == 0 ? l10n.paddingDescription : l10n.clipartWidth(width),
              style: hint),
        ],
      ),
    );
  }
}
