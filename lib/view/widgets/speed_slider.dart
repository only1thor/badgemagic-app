import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/models/badge_draft.dart';
import 'package:badgemagic/theme/app_colors.dart';
import 'package:badgemagic/view/widgets/section_title.dart';
import 'package:material_ui/material_ui.dart';

class SpeedSlider extends StatelessWidget {
  final int speed;
  final ValueChanged<int> onChanged;

  const SpeedSlider({super.key, required this.speed, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hint = TextStyle(fontSize: 13, color: context.colors.textMuted);
    return Column(
      children: [
        SectionTitle(
          l10n.speedTitle,
          trailing: Text(l10n.speedValue(BadgeDraft.maxSpeed, speed),
              style: hint.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()])),
        ),
        Slider(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          value: speed.toDouble(),
          min: BadgeDraft.minSpeed.toDouble(),
          max: BadgeDraft.maxSpeed.toDouble(),
          divisions: BadgeDraft.maxSpeed - BadgeDraft.minSpeed,
          semanticFormatterCallback: (value) =>
              l10n.speedValue(BadgeDraft.maxSpeed, value.round()),
          onChanged: (value) => onChanged(value.round()),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(l10n.slow, style: hint),
            Text(l10n.fast, style: hint),
          ],
        ),
      ],
    );
  }
}
