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
        actionIcon = Icons.refresh,
        skeletonItemCount = 0;

  /// 骨架屏：加载时先占住版面，页面结构不变，避免内容出现时整页跳动。
  const AppStateView.skeleton({super.key, int itemCount = 3})
      : icon = null,
        title = null,
        message = null,
        actionLabel = null,
        onAction = null,
        secondaryLabel = null,
        onSecondaryAction = null,
        actionIcon = Icons.refresh,
        skeletonItemCount = itemCount;

  const AppStateView.message({
    super.key,
    required this.icon,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondaryAction,
    this.actionIcon = Icons.refresh,
  })  : message = null,
        skeletonItemCount = 0;

  final IconData? icon;
  final String? title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondaryAction;
  final IconData actionIcon;

  /// 骨架屏占位块数量；0 表示不是骨架屏。
  final int skeletonItemCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (skeletonItemCount > 0) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < skeletonItemCount; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.md),
                  _SkeletonCard(theme: theme),
                ],
              ],
            ),
          ),
        ),
      );
    }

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

/// 骨架屏里的一块占位卡片。
class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.row),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Bar(
                      widthFactor: 0.55,
                      color: theme.colorScheme.surfaceContainerLow,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _Bar(
                      widthFactor: 0.35,
                      color: theme.colorScheme.surfaceContainerLow,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _Bar(
            widthFactor: 0.9,
            color: theme.colorScheme.surfaceContainerLow,
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.widthFactor, required this.color});

  final double widthFactor;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: 12,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
      ),
    );
  }
}