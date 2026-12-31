import 'package:flutter/material.dart';

/// 带单个行动按钮的提示条。
///
/// 用于"某一步没成功，但用户还能做点什么"的场景：说清发生了什么，
/// 并把下一步放在提示条上，就地可点，不让用户自己猜该怎么恢复。
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showActionSnackBar(
  BuildContext context, {
  required String message,
  required String actionLabel,
  required VoidCallback onAction,
  Duration duration = const Duration(seconds: 5),
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();

  return messenger.showSnackBar(
    SnackBar(
      duration: duration,
      content: Row(
        children: [
          Expanded(child: Text(message)),
          TextButton(
            onPressed: () {
              onAction();
              messenger.hideCurrentSnackBar();
            },
            child: Text(actionLabel),
          ),
        ],
      ),
    ),
  );
}
