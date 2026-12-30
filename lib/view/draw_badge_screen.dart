import 'package:badgemagic/utils/screen_orientation.dart';
import 'package:badgemagic/constants.dart';
import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/models/clipart.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/others/toast_utils.dart';
import 'package:badgemagic/providers/draw_badge_provider.dart';
import 'package:badgemagic/providers/image_converter_provider.dart';
import 'package:badgemagic/theme/app_colors.dart';
import 'package:badgemagic/utils/image_crop_screen.dart';
import 'package:badgemagic/view/widgets/clipart_padding_bar.dart';
import 'package:badgemagic/view/widgets/common_scaffold_widget.dart';
import 'package:badgemagic/view/widgets/draw_badge.dart';
import 'package:badgemagic/view/widgets/draw_shape_options_bar.dart';
import 'package:badgemagic/view/widgets/draw_tool_button.dart';
import 'package:badgemagic/view/widgets/save_clipart_name_dialog.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Draws a new clipart or changes a saved one.
///
/// Closes with the file name of the clipart once it is saved.
class DrawBadge extends StatefulWidget {
  /// The clipart to change, or null to draw a new one.
  final String? filename;
  final Clipart? clipart;

  const DrawBadge({super.key, this.filename, this.clipart});

  @override
  State<DrawBadge> createState() => _DrawBadgeState();
}

class _DrawBadgeState extends State<DrawBadge> {
  final DrawBadgeProvider _drawing = DrawBadgeProvider();
  late int _padding = widget.clipart?.padding ?? Clipart.defaultPadding;
  bool _showsShapes = false;
  bool _isSaving = false;

  Clipart get _clipart => Clipart(
        pixels: [
          for (final row in _drawing.getDrawViewGrid())
            [for (final isOn in row) isOn ? 1 : 0]
        ],
        padding: _padding,
      );

  bool get _hasChanges =>
      _drawing.canUndo ||
      _padding != (widget.clipart?.padding ?? Clipart.defaultPadding);

  @override
  void initState() {
    super.initState();
    if (widget.clipart != null) _drawing.load(widget.clipart!.pixels);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeRight,
      DeviceOrientation.landscapeLeft,
    ]);
  }

  @override
  void dispose() {
    setDefaultOrientations();
    _drawing.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final l10n = context.l10n;
    final clipart = _clipart;
    if (clipart.isEmpty) {
      ToastUtils().showToast(l10n.pleaseSelectClipart);
      return;
    }

    _isSaving = true;
    try {
      final files = FileHelper();
      var filename = widget.filename;
      if (filename == null) {
        final name = await showSaveClipartNameDialog(context);
        if (name == null || name.isEmpty) return;
        filename = await files.saveClipart(clipart, name);
      } else {
        await files.writeClipart(filename, clipart);
      }
      ToastUtils().showToast(l10n.clipartSavedSuccessfully);
      if (mounted) Navigator.of(context).pop(filename);
    } catch (e) {
      ToastUtils().showErrorToast('$e');
    } finally {
      _isSaving = false;
    }
  }

  Future<void> _importImage() async {
    final imageBytes = await ImageToBadgeConverter.pickImageBytes();
    if (imageBytes == null || !mounted) return;
    final l10n = context.l10n;
    final croppedBytes =
        await showImageCropScreen(context, imageBytes, aspectRatio: 44 / 11);
    if (croppedBytes == null || !mounted) return;
    final grid = ImageToBadgeConverter.convertBytesToGrid(croppedBytes);
    if (grid == null) return;
    _drawing.updateDrawViewGrid(grid);
    ToastUtils().showToast(l10n.imageImportedSuccessfully);
  }

  Future<void> _confirmDiscard() async {
    final l10n = context.l10n;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.discardDrawing),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.discard),
          ),
        ],
      ),
    );
    if ((discard ?? false) && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: _drawing,
      builder: (context, _) => PopScope(
        canPop: !_hasChanges,
        // A saved drawing also counts as changed, but closes with a result.
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _confirmDiscard();
        },
        child: CommonScaffold(
          key: const Key(drawBadgeScreen),
          resizeToAvoidBottomInset: false,
          title: widget.filename == null ? l10n.drawNew : l10n.edit,
          actions: [
            TextButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save),
              label: Text(l10n.save),
            ),
            const SizedBox(width: 12),
          ],
          body: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Center(
                        child: BMBadge(
                          provider: _drawing,
                          bounds: _clipart.isEmpty
                              ? null
                              : _drawing.usedColumns(_padding),
                        ),
                      ),
                    ),
                  ),
                  _buildTools(
                    iconSize: (width * 0.025).clamp(18.0, 26.0),
                    fontSize: (width * 0.012).clamp(10.0, 14.0),
                  ),
                  const SizedBox(height: 4),
                  _showsShapes
                      ? DrawShapeOptionsBar(
                          selectedShape: _drawing.selectedShape,
                          onSelect: _drawing.setShape,
                        )
                      : ClipartPaddingBar(
                          padding: _padding,
                          width: _clipart.width,
                          onChanged: (padding) =>
                              setState(() => _padding = padding),
                        ),
                  const SizedBox(height: 8),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTools({required double iconSize, required double fontSize}) {
    final l10n = context.l10n;
    final colors = context.colors;

    Widget tool(String label, VoidCallback? onPressed,
            {IconData? icon, String? iconAsset, bool selected = false}) =>
        Expanded(
          child: DrawToolButton(
            icon: icon,
            iconAsset: iconAsset,
            label: label,
            tint: onPressed == null
                ? colors.disabled
                : selected
                    ? colors.accent
                    : colors.onSurface,
            iconSize: iconSize,
            fontSize: fontSize,
            onPressed: onPressed,
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          tool(l10n.draw, () => _drawing.toggleIsDrawing(true),
              icon: Icons.edit, selected: _drawing.isDrawing),
          tool(l10n.erase, () => _drawing.toggleIsDrawing(false),
              iconAsset: 'assets/icons/eraser.svg',
              selected: !_drawing.isDrawing),
          tool(l10n.shapes, () {
            setState(() => _showsShapes = !_showsShapes);
            if (!_showsShapes) _drawing.setShape(DrawShape.freehand);
          }, icon: Icons.category, selected: _showsShapes),
          tool(l10n.import, _importImage, icon: Icons.image),
          tool(l10n.reset, _drawing.resetDrawViewGrid, icon: Icons.refresh),
          tool(l10n.undo, _drawing.canUndo ? _drawing.undo : null,
              icon: Icons.undo),
          tool(l10n.redo, _drawing.canRedo ? _drawing.redo : null,
              icon: Icons.redo),
        ],
      ),
    );
  }
}
