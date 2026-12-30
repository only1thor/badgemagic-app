import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/models/badge_draft.dart';
import 'package:badgemagic/theme/app_colors.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:badgemagic/view/widgets/preset_gifs.dart';
import 'package:material_ui/material_ui.dart';

/// The built-in animations and preset GIFs, which play without a message.
class AnimationGrid extends StatelessWidget {
  final BadgeDraft draft;
  final void Function({int mode, String? gif}) onSelected;

  const AnimationGrid(
      {super.key, required this.draft, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final items = [
      for (final gif in presetGifs)
        (
          name: localizedGifLabel(l10n, gif['path']!),
          icon: gifPreviewIcons[gif['path']] ?? Icons.gif,
          mode: 0,
          gif: gif['path'],
        ),
      for (final (mode, name, icon) in [
        (9, l10n.pacman, Icons.sports_esports),
        (10, l10n.chevron, Icons.chevron_left),
        (11, l10n.diamond, Icons.diamond),
        (12, l10n.brokenHearts, Icons.heart_broken),
        (13, l10n.cupid, Icons.favorite_border),
        (14, l10n.feet, Icons.directions_walk),
        (15, l10n.fishKiss, Icons.set_meal),
        (16, l10n.diagonal, Icons.change_history),
        (17, l10n.emergency, Icons.warning),
        (18, l10n.beatingHearts, Icons.favorite),
        (19, l10n.fireworks, Icons.celebration),
        (20, l10n.equalizer, Icons.equalizer),
      ])
        (name: name, icon: icon, mode: mode, gif: null),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 130,
        mainAxisExtent: 56 + MediaQuery.textScalerOf(context).scale(20),
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return _AnimationTile(
          name: item.name,
          icon: item.icon,
          selected: draft.isAnimation &&
              draft.gif == item.gif &&
              draft.mode == item.mode,
          onTap: () => onSelected(mode: item.mode, gif: item.gif),
        );
      },
    );
  }
}

class _AnimationTile extends StatelessWidget {
  final String name;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _AnimationTile({
    required this.name,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = selected ? colors.onSelected : colors.onSurface;
    final shape = BorderRadius.circular(AppRadius.medium);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.selected : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: shape,
          side: BorderSide(color: colors.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: shape,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
