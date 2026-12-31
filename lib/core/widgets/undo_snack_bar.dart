import 'package:flutter/material.dart';

import 'action_snack_bar.dart';

/// 带撤销的提示条。
///
/// 用于可以安全回退的动作：先做，再给退路。
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showUndoSnackBar(
  BuildContext context, {
  required String message,
  required String actionLabel,
  required VoidCallback onUndo,
  Duration duration = const Duration(seconds: 3),
}) {
  return showActionSnackBar(
    context,
    message: message,
    actionLabel: actionLabel,
    onAction: onUndo,
    duration: duration,
  );
}