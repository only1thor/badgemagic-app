import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/models/data.dart';
import 'package:badgemagic/models/messages.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/others/toast_utils.dart';
import 'package:badgemagic/providers/badge_message_provider.dart';
import 'package:badgemagic/providers/badge_slot_provider.dart';
import 'package:badgemagic/providers/editor_session.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/theme/app_colors.dart';
import 'package:badgemagic/view/widgets/empty_state.dart';
import 'package:badgemagic/view/widgets/qr_share_dialog.dart';
import 'package:badgemagic/view/widgets/rename_badge_dialog.dart';
import 'package:badgemagic/view/widgets/saved_badge_card.dart';
import 'package:badgemagic/view/widgets/transfer_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The list of saved badges, with actions for one or several of them.
class SavedBadgesView extends StatelessWidget {
  final VoidCallback? onOpened;

  const SavedBadgesView({super.key, this.onOpened});

  Future<void> _open(BuildContext context, String filename) async {
    final opened = await context.read<EditorSession>().openBadge(filename);
    if (!context.mounted) return;
    if (opened) {
      onOpened?.call();
    } else {
      ToastUtils().showToast(context.l10n.failedToLoadBadgeData);
    }
  }

  Future<void> _transfer(BuildContext context, Map<String, dynamic> badge) {
    return runWithTransferDialog(
      context,
      () => BadgeMessageProvider().checkAndTransfer(
          null, null, null, null, null, null, badge, true, context),
    );
  }

  /// Sends the selected badges together. A badge has eight places.
  Future<void> _transferSelected(BuildContext context) {
    final badges =
        Map.fromEntries(context.read<InlineImageProvider>().savedBadgeCache);
    final messages = [
      for (final filename in context.read<BadgeSlotProvider>().selectedBadges)
        if (badges[filename] != null)
          Message.fromJson(badges[filename]!['messages'][0]),
    ];
    while (messages.length < BadgeSlotProvider.maxSelectedBadges) {
      messages.add(Message(text: []));
    }
    return _transfer(context, Data(messages: messages).toJson());
  }

  Future<void> _delete(BuildContext context, List<String> filenames) async {
    final l10n = context.l10n;
    final session = context.read<EditorSession>();
    final messenger = ScaffoldMessenger.of(context);
    final files = FileHelper();
    final deleted = <DeletedFile>[];
    for (final filename in filenames) {
      final file = await files.deleteWithUndo(filename);
      if (file == null) continue;
      deleted.add(file);
      await session.deleted(filename);
    }
    if (deleted.isEmpty) return;
    showUndoSnackBarOn(
      messenger,
      message: deleted.length == 1
          ? l10n.itemDeleted(FileHelper.badgeName(deleted.single.filename))
          : l10n.badgesDeletedSuccessfully,
      undoLabel: l10n.undo,
      onUndo: () async {
        // The last one restored ends up first in the list.
        for (final file in deleted.reversed) {
          await files.restore(file);
        }
      },
    );
  }

  Future<void> _rename(BuildContext context, String filename) async {
    final session = context.read<EditorSession>();
    final renamed = await showDialog<String>(
      context: context,
      builder: (_) => RenameBadgeDialog(filename: filename),
    );
    if (renamed != null) session.renamed(filename, renamed);
  }

  Future<void> _share(BuildContext context,
      MapEntry<String, Map<String, dynamic>> badge) async {
    final l10n = context.l10n;
    final asFile = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.insert_drive_file_outlined),
              title: Text(l10n.shareAsFile),
              onTap: () => Navigator.pop(sheetContext, true),
            ),
            ListTile(
              leading: const Icon(Icons.qr_code),
              title: Text(l10n.shareViaQrCode),
              onTap: () => Navigator.pop(sheetContext, false),
            ),
          ],
        ),
      ),
    );
    if (asFile == null || !context.mounted) return;
    if (asFile) {
      await FileHelper().shareBadgeData(badge.key);
    } else {
      showBadgeQrDialog(context, badge.value, FileHelper.badgeName(badge.key));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final badges = context.watch<InlineImageProvider>().savedBadgeCache;
    final selection = context.watch<BadgeSlotProvider>();
    final openFilename =
        context.select((EditorSession session) => session.filename);

    if (badges.isEmpty) {
      return EmptyState(
        title: l10n.noSavedBadges,
        message: l10n.noSavedBadgesMessage,
      );
    }

    return Column(
      children: [
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: badges.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final badge = badges[index];
              final isSelected = selection.isSelected(badge.key);
              return SavedBadgeCard(
                key: ValueKey(badge.key),
                badge: badge,
                isOpen: badge.key == openFilename,
                isSelecting: selection.isSelecting,
                isSelected: isSelected,
                onTap: !selection.isSelecting
                    ? () => _open(context, badge.key)
                    : isSelected || selection.canSelectMore
                        ? () => selection.toggleSelection(badge.key)
                        : null,
                onLongPress: () {
                  if (selection.isSelecting) return;
                  selection.startSelecting();
                  selection.toggleSelection(badge.key);
                },
                onTransfer: () => _transfer(context, badge.value),
                onAction: (action) => switch (action) {
                  BadgeAction.rename => _rename(context, badge.key),
                  BadgeAction.duplicate =>
                    FileHelper().duplicateBadge(badge.key),
                  BadgeAction.share => _share(context, badge),
                  BadgeAction.delete => _delete(context, [badge.key]),
                },
              );
            },
          ),
        ),
        if (selection.isSelecting)
          _SelectionBar(
            count: selection.selectedBadges.length,
            onDelete: () async {
              final filenames = selection.selectedBadges.toList();
              selection.clearSelections();
              await _delete(context, filenames);
            },
            onTransfer: () => _transferSelected(context),
          ),
      ],
    );
  }
}

class _SelectionBar extends StatelessWidget {
  final int count;
  final VoidCallback onDelete;
  final VoidCallback onTransfer;

  const _SelectionBar({
    required this.count,
    required this.onDelete,
    required this.onTransfer,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: count == 0
            ? SizedBox(
                height: 52,
                child: Center(
                  child: Text(
                    l10n.selectBadgesHint(BadgeSlotProvider.maxSelectedBadges),
                    style: TextStyle(color: colors.textMuted),
                  ),
                ),
              )
            : Row(
                children: [
                  IconButton(
                    onPressed: onDelete,
                    tooltip: l10n.deleteSelected,
                    icon: const Icon(Icons.delete_outline),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onTransfer,
                      icon: const Icon(Icons.send_to_mobile),
                      label: Text(l10n.transferCount(count)),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
