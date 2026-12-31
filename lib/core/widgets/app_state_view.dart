import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// 全局统一的加载 / 空态 / 错误态视图。
///
/// 页面只描述"发生了什么"和"用户下一步能做什么"，排版、按钮层级与文案位置
/// 由这里统一，避免同一个空态在四个页面长得不一样。
class AppStateView extends StatelessWidget {
  const AppStateView.loading({super.key, this.message})
      : icon = null,
        title = null,
        actionLabel = null,
        onAction = null,
        secondaryLabel = null,
        onSecondaryAction = null,
        actionIcon = Icons.refresh;

  const AppStateView.message({
    super.key,
    required this.icon,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondaryAction,
    this.actionIcon = Icons.refresh,
  }) : message = null;

  final IconData? icon;
  final String? title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondaryAction;
  final IconData actionIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (icon == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.lg),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: theme.colorScheme.primary),
              const SizedBox(height: AppSpacing.lg),
              Text(
                title!,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              if (actionLabel != null || secondaryLabel != null) ...[
                const SizedBox(height: AppSpacing.xl),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.md,
                  alignment: WrapAlignment.center,
                  children: [
                    if (actionLabel != null)
                      FilledButton.icon(
                        onPressed: onAction,
                        icon: Icon(actionIcon),
                        label: Text(actionLabel!),
                      ),
                    if (secondaryLabel != null)
                      OutlinedButton(
                        onPressed: onSecondaryAction,
                        child: Text(secondaryLabel!),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
