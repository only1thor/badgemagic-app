import 'package:badgemagic/theme/app_colors.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:badgemagic/communication/connect_state.dart';
import '../../constants.dart';

enum BleDialogStatus { searching, connecting, transferring, success, error }

class BleProgressDialog extends StatelessWidget {
  final BleDialogStatus status;
  final double progress;
  final String message;

  const BleProgressDialog({
    super.key,
    required this.status,
    required this.progress,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final bool isFinished =
        status == BleDialogStatus.success || status == BleDialogStatus.error;

    return PopScope(
        canPop: false,
        child: AlertDialog(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.large.r)),
            contentPadding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 8.h),
            actionsPadding: EdgeInsets.only(bottom: 8.h),
            content: SizedBox(
              width: 150.w,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(height: 12.h),
                  _buildIconOrAnimation(context),
                  SizedBox(height: 16.h),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600,
                      color: context.colors.onSurface,
                    ),
                  ),
                  if (status == BleDialogStatus.transferring) ...[
                    SizedBox(height: 12.h),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.small.r),
                      child: LinearProgressIndicator(
                        value: progress,
                        backgroundColor: context.colors.muted,
                        color: colorPrimary,
                        minHeight: 6.h,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              if (isFinished)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: context.colors.onSurface,
                    textStyle:
                        TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: Text(MaterialLocalizations.of(context).okButtonLabel),
                ),
              if (!isFinished)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: context.colors.onSurface,
                    textStyle:
                        TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    ConnectState.stopAllBleOperations();
                    Navigator.of(context).pop(false);
                  },
                  child:
                      Text(MaterialLocalizations.of(context).cancelButtonLabel),
                ),
            ]));
  }

  Widget _buildIconOrAnimation(BuildContext context) {
    switch (status) {
      case BleDialogStatus.searching:
        return _TweakedPulseAnimation(
          child: Icon(Icons.bluetooth_searching,
              size: 44, color: context.colors.accent),
        );
      case BleDialogStatus.connecting:
        return Icon(Icons.bluetooth_connected,
            size: 44, color: context.colors.accent);
      case BleDialogStatus.transferring:
        return Icon(Icons.swap_vertical_circle_outlined,
            size: 44, color: context.colors.accent);
      case BleDialogStatus.success:
        return Icon(Icons.check_circle_outline,
            size: 44, color: context.colors.accent);
      case BleDialogStatus.error:
        return Icon(Icons.error_outline_rounded,
            size: 44, color: context.colors.accent);
    }
  }
}

class _TweakedPulseAnimation extends StatefulWidget {
  final Widget child;
  const _TweakedPulseAnimation({required this.child});

  @override
  State<_TweakedPulseAnimation> createState() => _TweakedPulseAnimationState();
}

class _TweakedPulseAnimationState extends State<_TweakedPulseAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1000))
      ..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.8, end: 1.0)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(scale: _animation, child: widget.child);
  }
}
