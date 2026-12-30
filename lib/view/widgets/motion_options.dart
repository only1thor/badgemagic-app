import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/theme/app_colors.dart';
import 'package:badgemagic/view/widgets/section_title.dart';
import 'package:material_ui/material_ui.dart';

/// The names of the ways a message can move, in the order of `animationMap`.
List<String> motionNames(AppLocalizations l10n) => [
      l10n.animationLeft,
      l10n.animationRight,
      l10n.animationUp,
      l10n.animationDown,
      l10n.animationFixed,
      l10n.animationSplitting,
      l10n.animationSnowflake,
      l10n.animationPicture,
      l10n.animationLaser,
    ];

class MotionOptions extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onSelected;

  const MotionOptions(
      {super.key, required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final names = motionNames(context.l10n);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(context.l10n.motion),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            for (final (mode, name) in names.indexed)
              OptionChip(
                label: name,
                selected: mode == selected,
                onSelected: () => onSelected(mode),
              ),
          ],
        ),
      ],
    );
  }
}

class EffectOptions extends StatelessWidget {
  final Set<int> selected;
  final ValueChanged<int> onToggled;

  const EffectOptions(
      {super.key, required this.selected, required this.onToggled});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(l10n.effectsTitle),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            for (final (effect, name, icon) in [
              (1, l10n.flashEffect, Icons.flash_on),
              (2, l10n.marqueeEffect, Icons.crop_free),
              (0, l10n.invertEffect, Icons.invert_colors),
            ])
              OptionChip(
                label: name,
                icon: icon,
                selected: selected.contains(effect),
                onSelected: () => onToggled(effect),
              ),
          ],
        ),
      ],
    );
  }
}

class OptionChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onSelected;

  const OptionChip({
    super.key,
    required this.label,
    this.icon,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = selected ? colors.onSelected : colors.onSurface;
    return ChoiceChip(
      label: Text(label),
      avatar: icon == null ? null : Icon(icon, size: 18, color: color),
      labelStyle: TextStyle(color: color),
      selected: selected,
      onSelected: (_) => onSelected(),
    );
  }
}
