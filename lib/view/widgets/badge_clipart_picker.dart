import 'package:badgemagic/theme/app_colors.dart';
import 'package:badgemagic/constants.dart';
import 'package:badgemagic/providers/editor_session.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:badgemagic/view/widgets/vector_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Opens the clipart picker as a panel that slides up from the bottom.
///
/// The panel ends right below [anchorKey], so that the badge preview and the
/// text field stay visible while cliparts are added.
Future<void> showBadgeClipartPicker(
  BuildContext context, {
  required GlobalKey anchorKey,
}) {
  FocusManager.instance.primaryFocus?.unfocus();

  final double screenHeight = MediaQuery.sizeOf(context).height;
  final anchor = anchorKey.currentContext?.findRenderObject() as RenderBox?;
  final double anchorBottom =
      anchor?.localToGlobal(Offset(0, anchor.size.height)).dy ?? 0;
  final double height = (screenHeight - anchorBottom)
      .clamp(screenHeight * 0.4, screenHeight * 0.7);

  final editor = context.read<EditorSession>();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.colors.ground,
    barrierColor: colorTransparent,
    elevation: 16,
    isScrollControlled: true,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius:
          BorderRadius.vertical(top: Radius.circular(AppRadius.large)),
    ),
    builder: (_) => SizedBox(
      height: height,
      child: SafeArea(top: false, child: BadgeClipartPicker(editor: editor)),
    ),
  );
}

class BadgeClipartPicker extends StatefulWidget {
  final EditorSession editor;

  const BadgeClipartPicker({super.key, required this.editor});

  @override
  State<BadgeClipartPicker> createState() => _BadgeClipartPickerState();
}

class _BadgeClipartPickerState extends State<BadgeClipartPicker> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.colors.border,
                borderRadius: BorderRadius.circular(AppRadius.small),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: const Icon(Icons.close),
              ),
            ),
          ],
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Scrollbar(
              controller: _controller,
              thumbVisibility: true,
              trackVisibility: true,
              thickness: 4.0,
              radius: const Radius.circular(AppRadius.medium),
              child: VectorGridView(
                  controller: _controller, editor: widget.editor),
            ),
          ),
        ),
      ],
    );
  }
}
