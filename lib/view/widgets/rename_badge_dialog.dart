import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/others/toast_utils.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for a new name for a saved badge and renames it. Closes with the new
/// file name, or with nothing if the badge kept its name.
class RenameBadgeDialog extends StatefulWidget {
  final String filename;

  const RenameBadgeDialog({super.key, required this.filename});

  @override
  State<RenameBadgeDialog> createState() => _RenameBadgeDialogState();
}

class _RenameBadgeDialogState extends State<RenameBadgeDialog> {
  late final String _currentName = FileHelper.badgeName(widget.filename);
  late final TextEditingController _controller =
      TextEditingController.fromValue(TextEditingValue(
    text: _currentName,
    selection: TextSelection(baseOffset: 0, extentOffset: _currentName.length),
  ));
  String? _error;
  bool _isRenaming = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _rename() async {
    if (_isRenaming) return;
    final l10n = context.l10n;
    final name = _controller.text.trim();
    if (name == _currentName) return Navigator.of(context).pop();
    if (name.isEmpty) return setState(() => _error = l10n.badgeNameEmpty);
    if (FileHelper.hasPathSeparator(name)) {
      return setState(() => _error = l10n.badgeNameInvalidCharacters);
    }

    setState(() => _isRenaming = true);
    final files = FileHelper();
    final isTaken = name.toLowerCase() != _currentName.toLowerCase() &&
        await files.uniqueBadgeName(name) != name;
    final isRenamed =
        !isTaken && await files.renameBadge(widget.filename, name);
    if (!mounted) return;
    if (isRenamed) {
      ToastUtils().showToast(l10n.badgeRenamedSuccessfully);
      return Navigator.of(context).pop('$name.json');
    }
    setState(() {
      _isRenaming = false;
      _error = isTaken ? l10n.badgeAlreadyExists : l10n.couldNotRenameBadge;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.renameBadge),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 200,
        decoration: InputDecoration(
          labelText: l10n.newName,
          errorText: _error,
        ),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _rename(),
      ),
      actions: [
        TextButton(
          onPressed: _isRenaming ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: _isRenaming ? null : _rename,
          child: Text(l10n.rename),
        ),
      ],
    );
  }
}
