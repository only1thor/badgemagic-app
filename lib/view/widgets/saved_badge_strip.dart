import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/theme/app_colors.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:badgemagic/theme/color.dart';
import 'package:badgemagic/view/widgets/led_thumbnail.dart';
import 'package:badgemagic/view/widgets/section_title.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The saved badges in a row, so that each is one tap away while editing.
class SavedBadgeStrip extends StatelessWidget {
  static const double _tileWidth = 116;

  final String? openFilename;
  final VoidCallback onNew;
  final ValueChanged<String> onOpen;
  final VoidCallback onSeeAll;

  const SavedBadgeStrip({
    super.key,
    required this.openFilename,
    required this.onNew,
    required this.onOpen,
    required this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final badges = context.watch<InlineImageProvider>().savedBadgeCache;
    return Column(
      children: [
        SectionTitle(
          l10n.savedBadges,
          trailing: badges.isEmpty
              ? const SizedBox(height: 44)
              : TextButton(onPressed: onSeeAll, child: Text(l10n.seeAll)),
        ),
        SizedBox(
          height: 48 + MediaQuery.textScalerOf(context).scale(18),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: badges.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              if (index == 0) {
                return _StripTile(
                  selected: openFilename == null,
                  onTap: onNew,
                  label: l10n.newBadge,
                  child: Center(
                    child: Icon(Icons.add, color: context.colors.accent),
                  ),
                );
              }
              final badge = badges[index - 1];
              return _StripTile(
                key: ValueKey(badge.key),
                selected: badge.key == openFilename,
                onTap: () => onOpen(badge.key),
                label: FileHelper.badgeName(badge.key),
                child: LedThumbnail(badge: badge.value),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _StripTile extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final String label;
  final Widget child;

  const _StripTile({
    super.key,
    required this.selected,
    required this.onTap,
    required this.label,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = BorderRadius.circular(AppRadius.medium);
    return SizedBox(
      width: SavedBadgeStrip._tileWidth,
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: shape,
            side: BorderSide(
              color: selected ? colorPrimary : colors.border,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: shape,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                children: [
                  Expanded(child: child),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
