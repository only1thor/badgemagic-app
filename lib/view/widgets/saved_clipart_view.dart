import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/others/toast_utils.dart';
import 'package:badgemagic/providers/editor_session.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/theme/app_colors.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:badgemagic/view/draw_badge_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

enum _ClipartAction { edit, share, delete }

/// The saved drawings. Tapping one adds it to the open badge.
class SavedClipartView extends StatelessWidget {
  final VoidCallback? onAdded;

  const SavedClipartView({super.key, this.onAdded});

  Future<void> _add(BuildContext context, String filename) async {
    final key = context.read<InlineImageProvider>().clipartKey(filename);
    if (key == null) {
      ToastUtils().showErrorToast(context.l10n.couldNotAddClipartToBadge);
      return;
    }
    await context.read<EditorSession>().addClipart(key);
    onAdded?.call();
  }

  Future<void> _delete(BuildContext context, String filename) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final session = context.read<EditorSession>();
    final files = FileHelper();
    final deleted = await files.deleteWithUndo(filename);
    if (deleted == null) return;
    session.refreshPreview();
    showUndoSnackBarOn(
      messenger,
      message: l10n.itemDeleted(l10n.clipart),
      undoLabel: l10n.undo,
      onUndo: () async {
        await files.restore(deleted);
        session.refreshPreview();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final images = context.watch<InlineImageProvider>();
    final filenames = images.clipartsCache.keys.toList()
      ..sort((a, b) => b.compareTo(a));
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        mainAxisExtent: 116,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: filenames.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return _ClipartTile(
            onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const DrawBadge())),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add, color: context.colors.accent),
                Text(l10n.drawNew),
              ],
            ),
          );
        }

        final filename = filenames[index - 1];
        final clipart = images.clipartsCache[filename]!;
        final thumbnail = images.imageCache[images.clipartKey(filename)];
        return _ClipartTile(
          key: ValueKey(filename),
          onTap: () => _add(context, filename),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                    child: thumbnail == null
                        ? null
                        : Image.memory(
                            thumbnail,
                            color: context.colors.onSurface,
                            fit: BoxFit.contain,
                            width: double.infinity,
                            height: 44,
                            filterQuality: FilterQuality.none,
                            gaplessPlayback: true,
                          ),
                  ),
                ),
              ),
              Row(
                children: [
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.clipartWidth(clipart.width),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12, color: context.colors.textMuted),
                    ),
                  ),
                  PopupMenuButton<_ClipartAction>(
                    tooltip: l10n.moreOptions,
                    onSelected: (action) => switch (action) {
                      _ClipartAction.edit =>
                        Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) =>
                              DrawBadge(filename: filename, clipart: clipart),
                        )),
                      _ClipartAction.share =>
                        FileHelper().exportClipart(filename),
                      _ClipartAction.delete => _delete(context, filename),
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                          value: _ClipartAction.edit, child: Text(l10n.edit)),
                      PopupMenuItem(
                          value: _ClipartAction.share, child: Text(l10n.share)),
                      PopupMenuItem(
                          value: _ClipartAction.delete,
                          child: Text(l10n.delete)),
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ClipartTile extends StatelessWidget {
  final VoidCallback onTap;
  final Widget child;

  const _ClipartTile({super.key, required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: child,
      ),
    );
  }
}
