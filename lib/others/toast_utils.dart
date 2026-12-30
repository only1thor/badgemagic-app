import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/others/globals.dart' as globals;
import 'package:badgemagic/theme/app_radius.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class ToastUtils {
  void showToast(
    String message, {
    Duration duration = const Duration(seconds: 3),
  }) {
    globals.scaffoldMessengerKey.currentState!.showSnackBar(
      SnackBar(
        margin: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10),
        elevation: 10,
        duration: duration,
        content: Row(
          children: [
            const Image(
              image: AssetImage('assets/icons/icon.png'),
              height: 20,
            ),
            const SizedBox(width: 10),
            Flexible(child: Text(message)),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.medium),
        ),
        dismissDirection: DismissDirection.startToEnd,
      ),
    );
  }

  void showErrorToast(String message) {
    showToast('Error: $message');
  }
}

/// Tells what just happened and offers to take it back.
void showUndoSnackBar(BuildContext context,
        {required String message, required VoidCallback onUndo}) =>
    showUndoSnackBarOn(ScaffoldMessenger.of(context),
        message: message, undoLabel: context.l10n.undo, onUndo: onUndo);

/// Like [showUndoSnackBar], for when the context may be gone by now.
void showUndoSnackBarOn(
  ScaffoldMessengerState messenger, {
  required String message,
  required String undoLabel,
  required VoidCallback onUndo,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      persist: false,
      duration: const Duration(seconds: 6),
      action: SnackBarAction(label: undoLabel, onPressed: onUndo),
    ));
}
