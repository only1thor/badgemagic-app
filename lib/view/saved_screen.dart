import 'package:badgemagic/constants.dart';
import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/others/toast_utils.dart';
import 'package:badgemagic/providers/badge_slot_provider.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/view/qr_scan_screen.dart';
import 'package:badgemagic/view/widgets/common_scaffold_widget.dart';
import 'package:badgemagic/view/widgets/saved_badges_view.dart';
import 'package:badgemagic/view/widgets/saved_clipart_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Everything that was saved: badges and drawings.
class SavedScreen extends StatefulWidget {
  /// Called after a badge or clipart was opened in the editor.
  final VoidCallback? onOpened;
  final bool showsClipart;

  const SavedScreen({super.key, this.onOpened, this.showsClipart = false});

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  final BadgeSlotProvider _selection = BadgeSlotProvider();
  late bool _showsClipart = widget.showsClipart;

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    if (_showsClipart) {
      await FileHelper().importClipart(context);
      return;
    }
    final l10n = context.l10n;
    final fromFile = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.insert_drive_file_outlined),
              title: Text(l10n.importFromFile),
              onTap: () => Navigator.pop(sheetContext, true),
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: Text(l10n.scanQrCode),
              onTap: () => Navigator.pop(sheetContext, false),
            ),
          ],
        ),
      ),
    );
    if (fromFile == null || !mounted) return;
    final images = context.read<InlineImageProvider>();
    if (fromFile) {
      if (!await FileHelper().importBadgeData(context)) return;
    } else {
      final badge = await Navigator.of(context).push<Map<String, dynamic>>(
        MaterialPageRoute(builder: (_) => const QrScanScreen()),
      );
      if (badge == null) return;
      if (!await FileHelper().importBadgeFromJson(badge)) {
        ToastUtils().showToast(l10n.couldNotImportBadgeFromQr);
        return;
      }
    }
    await images.reloadSavedBadgeCache();
    ToastUtils().showToast(l10n.badgeImportedSuccessfully);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ChangeNotifierProvider.value(
      value: _selection,
      child: ListenableBuilder(
        listenable: _selection,
        builder: (context, _) {
          final hasBadges =
              context.watch<InlineImageProvider>().savedBadgeCache.isNotEmpty;
          return PopScope(
            canPop: !_selection.isSelecting,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _selection.clearSelections();
            },
            child: CommonScaffold(
              key: const Key(savedBadgeScreen),
              title: l10n.saved,
              actions: [
                if (_selection.isSelecting)
                  TextButton(
                    onPressed: _selection.clearSelections,
                    child: Text(l10n.cancel),
                  )
                else ...[
                  if (!_showsClipart && hasBadges)
                    TextButton(
                      onPressed: _selection.startSelecting,
                      child: Text(l10n.select),
                    ),
                  TextButton(onPressed: _import, child: Text(l10n.import)),
                ],
                const SizedBox(width: 8),
              ],
              body: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(value: false, label: Text(l10n.badges)),
                          ButtonSegment(value: true, label: Text(l10n.clipart)),
                        ],
                        selected: {_showsClipart},
                        onSelectionChanged: (selection) {
                          _selection.clearSelections();
                          setState(() => _showsClipart = selection.first);
                        },
                      ),
                    ),
                  ),
                  Expanded(
                    child: _showsClipart
                        ? SavedClipartView(onAdded: widget.onOpened)
                        : SavedBadgesView(onOpened: widget.onOpened),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
