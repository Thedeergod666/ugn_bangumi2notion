import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// 过期数据提示条。
///
/// 用于"展示的是旧数据"的情况：说清数据来自什么时候，并把重新拉取的入口
/// 放在提示条上，别让用户把旧内容当成刚更新的。
class StaleCacheBanner extends StatelessWidget {
  const StaleCacheBanner({
    super.key,
    required this.cacheDate,
    required this.onRefresh,
  });

  final String cacheDate;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            Icon(
              Icons.history,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                '这份推荐来自 $cacheDate 的缓存，今天的还没拉到',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            TextButton(
              onPressed: onRefresh,
              child: const Text('刷新'),
            ),
          ],
        ),
      ),
    );
  }
}
