import 'package:badgemagic/constants.dart';
import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/models/speed.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/storage/badge_loader_helper.dart';
import 'package:badgemagic/theme/app_colors.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:badgemagic/view/widgets/led_thumbnail.dart';
import 'package:badgemagic/view/widgets/motion_options.dart';
import 'package:material_ui/material_ui.dart';

enum BadgeAction { rename, duplicate, share, delete }

class SavedBadgeCard extends StatelessWidget {
  final MapEntry<String, Map<String, dynamic>> badge;

  /// Whether this badge is open in the editor.
  final bool isOpen;
  final bool isSelecting;
  final bool isSelected;
  final VoidCallback? onTap;
  final VoidCallback onLongPress;
  final VoidCallback onTransfer;
  final ValueChanged<BadgeAction> onAction;

  const SavedBadgeCard({
    super.key,
    required this.badge,
    this.isOpen = false,
    required this.isSelecting,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
    required this.onTransfer,
    required this.onAction,
  });

  String _summary(BuildContext context) {
    final l10n = context.l10n;
    final message = FileHelper().jsonToData(badge.value).messages.first;
    final mode = BadgeLoaderHelper.parseAnimationMode(message.mode);
    final names = motionNames(l10n);
    return l10n.badgeSummary(
      mode < names.length ? names[mode] : l10n.animation,
      Speed.getIntValue(message.speed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final isMarked = isSelecting ? isSelected : isOpen;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(
          color: isMarked ? colorPrimary : colors.border,
          width: isMarked ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LedThumbnail(badge: badge.value),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (isSelecting)
                    Checkbox(
                      value: isSelected,
                      onChanged: onTap == null ? null : (_) => onTap!(),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          FileHelper.badgeName(badge.key),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          _summary(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              TextStyle(fontSize: 13, color: colors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  if (!isSelecting) ...[
                    TextButton(
                      onPressed: onTransfer,
                      child: Text(l10n.transferButton),
                    ),
                    PopupMenuButton<BadgeAction>(
                      tooltip: l10n.moreOptions,
                      onSelected: onAction,
                      itemBuilder: (_) => [
                        for (final (action, icon, label) in [
                          (
                            BadgeAction.rename,
                            Icons.edit_outlined,
                            l10n.rename
                          ),
                          (BadgeAction.duplicate, Icons.copy, l10n.duplicate),
                          (BadgeAction.share, Icons.share, l10n.share),
                          (
                            BadgeAction.delete,
                            Icons.delete_outline,
                            l10n.delete
                          ),
                        ])
                          PopupMenuItem(
                            value: action,
                            child: Row(
                              children: [
                                Icon(icon, size: 20),
                                const SizedBox(width: 12),
                                Text(label),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ] else
                    const SizedBox(height: 48),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
