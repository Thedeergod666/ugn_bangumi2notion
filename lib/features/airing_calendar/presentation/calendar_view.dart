import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/content_module_theme_extension.dart';
import '../../../core/widgets/episode_badge.dart';
import '../../../core/widgets/progress_segments_bar.dart';
import '../../../core/widgets/view_mode_toggle.dart';
import '../../../models/bangumi_models.dart';
import '../../../models/progress_segments.dart';

class CalendarViewState {
  const CalendarViewState({
    required this.notionConfigured,
    required this.showRatings,
    required this.calendarViewMode,
    required this.selectedWeekday,
    required this.selectedWeekdayInfo,
    required this.selectedItems,
    required this.boundItems,
    required this.boundIds,
    required this.weekdayBoundCounts,
    required this.watchedEpisodes,
    required this.yougnScores,
    required this.lastWatchedAt,
    required this.detailCache,
    required this.releaseSummaryCache,
    required this.airEndDateCache,
  });

  final bool notionConfigured;
  final bool showRatings;
  final String calendarViewMode;
  final int selectedWeekday;
  final BangumiCalendarWeekday selectedWeekdayInfo;
  final List<BangumiCalendarItem> selectedItems;
  final List<BangumiCalendarItem> boundItems;
  final Set<int> boundIds;
  final Map<int, int> weekdayBoundCounts;
  final Map<int, int> watchedEpisodes;
  final Map<int, double?> yougnScores;
  final Map<int, DateTime?> lastWatchedAt;
  final Map<int, BangumiSubjectDetail> detailCache;
  final Map<int, EpisodeReleaseSummary> releaseSummaryCache;
  final Map<int, String?> airEndDateCache;
}

class CalendarViewCallbacks {
  const CalendarViewCallbacks({
    required this.onWeekdaySelected,
    required this.onCalendarViewModeChanged,
    required this.onTapSubject,
    required this.onCopyBoundSubjectTitle,
    required this.onCopyDaySubjectTitle,
    required this.onIncrementBoundSubject,
  });

  final ValueChanged<int> onWeekdaySelected;
  final ValueChanged<String> onCalendarViewModeChanged;
  final ValueChanged<int> onTapSubject;
  final ValueChanged<String> onCopyBoundSubjectTitle;
  final ValueChanged<String> onCopyDaySubjectTitle;
  final ValueChanged<int> onIncrementBoundSubject;
}

class CalendarView extends StatelessWidget {
  const CalendarView({
    super.key,
    required this.state,
    required this.callbacks,
  });

  final CalendarViewState state;
  final CalendarViewCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    final selectedItems = state.selectedItems;
    final isGallery = state.calendarViewMode == 'gallery';
    return LayoutBuilder(
      builder: (context, constraints) {
        // 宽屏是两栏工作台：左边「今天要追的」，右边「追番总览」。
        // 窄屏退回单栏；画廊模式保持整幅网格。
        final isWide = constraints.maxWidth >= 840;
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            if (!state.notionConfigured) _buildNoticeBanner(context),
            _buildOverviewBar(context),
            const SizedBox(height: AppSpacing.md),
            _buildWeekdaySelector(context),
            const SizedBox(height: AppSpacing.sm),
            if (selectedItems.isEmpty) ...[
              _buildEmptyDay(context),
              const SizedBox(height: AppSpacing.md),
              _buildBoundPanel(context),
            ] else if (isGallery) ...[
              _buildSectionHeader(context, _weekdayLabel()),
              const SizedBox(height: AppSpacing.sm),
              _buildGalleryGrid(context, selectedItems),
              const SizedBox(height: AppSpacing.md),
              _buildBoundPanel(context),
            ] else if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 7,
                    child: _buildTodayColumn(context, selectedItems),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    flex: 5,
                    child: _buildBoundPanel(context),
                  ),
                ],
              )
            else ...[
              _buildTodayColumn(context, selectedItems),
              const SizedBox(height: AppSpacing.md),
              _buildBoundPanel(context),
            ],
          ],
        );
      },
    );
  }

  DateTime _nextDateForWeekday(int weekday, DateTime now) {
    final base = DateTime(now.year, now.month, now.day);
    var diff = weekday - now.weekday;
    if (diff < 0) diff += 7;
    return base.add(Duration(days: diff));
  }

  String _weekdayLabel() {
    final weekday = state.selectedWeekdayInfo;
    if (weekday.cn.isNotEmpty) return weekday.cn;
    if (weekday.en.isNotEmpty) return weekday.en;
    return '周${weekday.id}';
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Divider(color: theme.colorScheme.outlineVariant),
        ),
      ],
    );
  }

  // 概览条：今天有几部、追到哪、还差多少，一眼看完全部进度。
  Widget _buildOverviewBar(BuildContext context) {
    final theme = Theme.of(context);
    final items = state.selectedItems;
    final boundCount =
        items.where((item) => state.boundIds.contains(item.id)).length;
    final pendingCount = items
        .where(
          (item) => (state.watchedEpisodes[item.id] ?? 0) < item.epsCount,
        )
        .length;
    final watchedTotal = items.fold<int>(
      0,
      (sum, item) => sum + (state.watchedEpisodes[item.id] ?? 0),
    );
    final episodeTotal = items.fold<int>(
      0,
      (sum, item) => sum + (item.epsCount > 0 ? item.epsCount : 1),
    );
    final latestWatch = _latestWatchMoment();

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      // 窄屏放不下就横向滚动，不硬挤；视图切换常驻右侧，不跟着滚走。
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 840;
          final gap = isWide ? AppSpacing.xl : AppSpacing.lg;
          final stats = <Widget>[
            _OverviewStat(value: '${items.length}', label: '今天要追'),
            SizedBox(width: gap),
            _OverviewStat(value: '$boundCount', label: '已在追'),
            SizedBox(width: gap),
            _OverviewStat(value: '$pendingCount', label: '还没追完'),
            SizedBox(width: gap),
            _OverviewStat(
              value: '$watchedTotal/$episodeTotal',
              label: '已追集数',
            ),
          ];
          final toggle = ViewModeToggle(
            mode: state.calendarViewMode,
            compact: true,
            onChanged: callbacks.onCalendarViewModeChanged,
          );
          if (isWide) {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ...stats,
                  const SizedBox(width: AppSpacing.xl),
                  if (latestWatch != null)
                    _InfoChip(
                      label: '最近观看 $latestWatch',
                      backgroundColor: theme.colorScheme.surfaceContainerHighest,
                      textColor: theme.colorScheme.onSurfaceVariant,
                      compact: true,
                    ),
                  const SizedBox(width: AppSpacing.lg),
                  toggle,
                ],
              ),
            );
          }
          // 窄屏：统计数字横着滚，最近观看改到右栏明细里看，切换键留在原地。
          // 右缘做渐隐，提示这一排还能往右滚。
          return Row(
            children: [
              Expanded(
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (bounds) => const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [Colors.white, Colors.white, Colors.transparent],
                    stops: [0.0, 0.88, 1.0],
                  ).createShader(bounds),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ...stats,
                        const SizedBox(width: AppSpacing.lg),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              toggle,
            ],
          );
        },
      ),
    );
  }

  String? _latestWatchMoment() {
    DateTime? latest;
    for (final value in state.lastWatchedAt.values) {
      if (value == null) continue;
      if (latest == null || value.isAfter(latest)) latest = value;
    }
    if (latest == null) return null;
    // 与右栏明细同一种时间写法，避免概览条和明细对不上。
    return _formatWatchMoment(latest);
  }

  Widget _buildEmptyDay(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.block),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: const Text('今天没有放送条目'),
    );
  }

  Widget _buildWeekdaySelector(BuildContext context) {
    const labels = <int, String>{
      1: '周一',
      2: '周二',
      3: '周三',
      4: '周四',
      5: '周五',
      6: '周六',
      7: '周日',
    };
    final now = DateTime.now();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: labels.entries.map((entry) {
          final weekday = entry.key;
          final isSelected = state.selectedWeekday == weekday;
          final boundCount = state.weekdayBoundCounts[weekday] ?? 0;
          final date = _nextDateForWeekday(weekday, now);
          final dateLabel = '${date.month}月${date.day}日';
          final label = weekday == now.weekday ? '今天' : entry.value;
          return Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: ChoiceChip(
              label: _WeekdayChipLabel(
                label: label,
                count: boundCount,
                dateLabel: dateLabel,
              ),
              selected: isSelected,
              onSelected: (_) => callbacks.onWeekdaySelected(weekday),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildNoticeBanner(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.lg),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.block),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              '未检测到 Notion 绑定信息，仅展示 Bangumi 放送列表。',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  // 左栏：今天要追的条目，一行一部，进度与 +1 都在行内。
  Widget _buildTodayColumn(
    BuildContext context,
    List<BangumiCalendarItem> items,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(context, '${_weekdayLabel()} · 今天要追的（${items.length}）'),
        const SizedBox(height: AppSpacing.sm),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _TodayRow(
              item: item,
              detail: state.detailCache[item.id],
              isBound: state.boundIds.contains(item.id),
              watchedEpisodes: state.watchedEpisodes[item.id] ?? 0,
              updatedEpisodes:
                  state.releaseSummaryCache[item.id]?.updatedEpisodes ?? 0,
              yougnScore: state.yougnScores[item.id],
              showRatings: state.showRatings,
              onTap: () => callbacks.onTapSubject(item.id),
              onLongPress: () => callbacks.onCopyDaySubjectTitle(
                item.nameCn.isNotEmpty ? item.nameCn : item.name,
              ),
              onIncrement: () => callbacks.onIncrementBoundSubject(item.id),
            ),
          ),
      ],
    );
  }

  // 右栏：追番总览，每个绑定条目的进度与更新情况。
  Widget _buildBoundPanel(BuildContext context) {
    final items = state.boundItems;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(context, '追番总览（${items.length}）'),
        const SizedBox(height: AppSpacing.sm),
        if (items.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.block),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Text(
              '还没绑定条目。绑定之后这里会显示每部的进度与更新情况。',
              style: theme.textTheme.bodySmall,
            ),
          )
        else
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _BoundSummaryRow(
                item: item,
                watchedEpisodes: state.watchedEpisodes[item.id] ?? 0,
                yougnScore: state.yougnScores[item.id],
                detail: state.detailCache[item.id],
                releaseSummary: state.releaseSummaryCache[item.id],
                lastWatchedAt: state.lastWatchedAt[item.id],
                showRatings: state.showRatings,
                onTap: () => callbacks.onTapSubject(item.id),
                onLongPress: () => callbacks.onCopyBoundSubjectTitle(
                  item.nameCn.isNotEmpty ? item.nameCn : item.name,
                ),
                onIncrement: () => callbacks.onIncrementBoundSubject(item.id),
              ),
            ),
      ],
    );
  }

  Widget _buildGalleryGrid(
    BuildContext context,
    List<BangumiCalendarItem> items,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final layout = _CalendarModuleLayout.fromWidth(width);
        final crossAxisCount = width >= 1200 ? 3 : 2;
        final childAspectRatio = layout.isNarrow ? 1.38 : 1.9;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: AppSpacing.md,
            mainAxisSpacing: AppSpacing.md,
            childAspectRatio: childAspectRatio,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return _CalendarItemCard(
              item: item,
              detail: state.detailCache[item.id],
              isBound: state.boundIds.contains(item.id),
              isGallery: true,
              watchedEpisodes: state.watchedEpisodes[item.id] ?? 0,
              releaseSummary: state.releaseSummaryCache[item.id],
              airEndDate: state.airEndDateCache[item.id],
              lastWatchedAt: state.lastWatchedAt[item.id],
              showRatings: state.showRatings,
              layout: layout,
              onTap: () => callbacks.onTapSubject(item.id),
              onLongPress: () => callbacks.onCopyDaySubjectTitle(
                item.nameCn.isNotEmpty ? item.nameCn : item.name,
              ),
            );
          },
        );
      },
    );
  }
}

/// 概览条上的一个数字。
class _OverviewStat extends StatelessWidget {
  const _OverviewStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.primary,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// 今天要追的条目：一行放下封面、标题、评分、进度与 +1。
class _TodayRow extends StatelessWidget {
  const _TodayRow({
    required this.item,
    required this.detail,
    required this.isBound,
    required this.watchedEpisodes,
    required this.updatedEpisodes,
    required this.yougnScore,
    required this.showRatings,
    required this.onTap,
    required this.onLongPress,
    required this.onIncrement,
  });

  final BangumiCalendarItem item;
  final BangumiSubjectDetail? detail;
  final bool isBound;
  final int watchedEpisodes;
  final int updatedEpisodes;
  final double? yougnScore;
  final bool showRatings;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moduleTheme = theme.extension<ContentModuleThemeExtension>() ??
        ContentModuleThemeExtension.fromScheme(theme.colorScheme);
    final title = item.nameCn.isNotEmpty ? item.nameCn : item.name;
    final bangumiScore = detail?.score;
    final hasBangumiScore =
        showRatings && bangumiScore != null && bangumiScore > 0;
    final total = _resolveTotalEpisodes(
      detail?.epsCount ?? item.epsCount,
      watchedEpisodes,
      updatedEpisodes,
    );

    return Material(
      color: isBound
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.22)
          : moduleTheme.containerColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.block),
        side: BorderSide(color: moduleTheme.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _CoverImage(
                url: item.imageUrl,
                width: 48,
                height: 64,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: moduleTheme.primaryTextColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (showRatings && yougnScore != null)
                          _InfoChip(
                            label: '悠gn ${yougnScore!.toStringAsFixed(1)}',
                            backgroundColor:
                                moduleTheme.progressRemainingColor,
                            textColor: moduleTheme.primaryTextColor,
                            compact: true,
                          ),
                        if (hasBangumiScore) ...[
                          const SizedBox(width: AppSpacing.xs),
                          _InfoChip(
                            label: 'BGM ${bangumiScore.toStringAsFixed(1)}',
                            backgroundColor:
                                moduleTheme.progressUpdatedColor,
                            textColor: moduleTheme.primaryTextColor,
                            compact: true,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ProgressSegmentsBar(
                      watched: watchedEpisodes,
                      updated: updatedEpisodes,
                      total: total,
                      watchedColor: moduleTheme.progressWatchedColor,
                      updatedColor: moduleTheme.progressUpdatedColor,
                      remainingColor: moduleTheme.progressRemainingColor,
                      height: 6,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Text(
                          '已追 $watchedEpisodes / 共 $total',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: moduleTheme.secondaryTextColor,
                          ),
                        ),
                        if (isBound) ...[
                          const SizedBox(width: AppSpacing.sm),
                          _InfoChip(
                            label: '已绑定',
                            backgroundColor:
                                moduleTheme.progressRemainingColor,
                            textColor: moduleTheme.primaryTextColor,
                            compact: true,
                          ),
                        ],
                        const Spacer(),
                        if (isBound)
                          _BoundQuickActionButton(onPressed: onIncrement),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 右栏的追番汇总：进度 + 最近更新 / 下次更新 / 最近观看。
class _BoundSummaryRow extends StatelessWidget {
  const _BoundSummaryRow({
    required this.item,
    required this.watchedEpisodes,
    required this.yougnScore,
    required this.detail,
    required this.releaseSummary,
    required this.lastWatchedAt,
    required this.showRatings,
    required this.onTap,
    required this.onLongPress,
    required this.onIncrement,
  });

  final BangumiCalendarItem item;
  final int watchedEpisodes;
  final double? yougnScore;
  final BangumiSubjectDetail? detail;
  final EpisodeReleaseSummary? releaseSummary;
  final DateTime? lastWatchedAt;
  final bool showRatings;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moduleTheme = theme.extension<ContentModuleThemeExtension>() ??
        ContentModuleThemeExtension.fromScheme(theme.colorScheme);
    final title = item.nameCn.isNotEmpty ? item.nameCn : item.name;
    final summary = releaseSummary ?? EpisodeReleaseSummary.empty;
    final updated = summary.updatedEpisodes;
    final bangumiScore = detail?.score;
    final hasBangumiScore =
        showRatings && bangumiScore != null && bangumiScore > 0;
    final total = _resolveTotalEpisodes(
      detail?.epsCount ?? item.epsCount,
      watchedEpisodes,
      updated,
    );
    final missingCount = max(0, updated - watchedEpisodes);
    final cadenceLabel =
        _formatWeeklyUpdateLabel(summary.nextAiredAt, item.airWeekday);
    final watchStatusLabel = cadenceLabel.isEmpty ? '看到' : '$cadenceLabel ·';
    final watchStatusValue = watchedEpisodes > 0
        ? (cadenceLabel.isEmpty
            ? 'EP$watchedEpisodes'
            : '看到 EP$watchedEpisodes')
        : (cadenceLabel.isEmpty ? '-' : '看到 -');

    return Material(
      color: moduleTheme.containerColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.block),
        side: BorderSide(color: moduleTheme.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _CoverImage(
                url: item.imageUrl,
                width: 48,
                height: 64,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: moduleTheme.primaryTextColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (showRatings && yougnScore != null)
                          _InfoChip(
                            label: '悠gn ${yougnScore!.toStringAsFixed(1)}',
                            backgroundColor:
                                moduleTheme.progressRemainingColor,
                            textColor: moduleTheme.primaryTextColor,
                            compact: true,
                          ),
                        if (hasBangumiScore) ...[
                          const SizedBox(width: AppSpacing.xs),
                          _InfoChip(
                            label: 'BGM ${bangumiScore.toStringAsFixed(1)}',
                            backgroundColor:
                                moduleTheme.progressUpdatedColor,
                            textColor: moduleTheme.primaryTextColor,
                            compact: true,
                          ),
                        ],
                        if (missingCount > 0) ...[
                          const SizedBox(width: AppSpacing.xs),
                          _CompactUnreadBadge(
                            count: missingCount,
                            backgroundColor: moduleTheme.badgeColor,
                            textColor: moduleTheme.badgeTextColor,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ProgressSegmentsBar(
                      watched: watchedEpisodes,
                      updated: updated,
                      total: total,
                      watchedColor: moduleTheme.progressWatchedColor,
                      updatedColor: moduleTheme.progressUpdatedColor,
                      remainingColor: moduleTheme.progressRemainingColor,
                      height: 8,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _LabeledValueRow(
                      label: watchStatusLabel,
                      value: watchStatusValue,
                      highlightLabel: cadenceLabel.isNotEmpty,
                    ),
                    _LabeledValueRow(
                      label: '最近更新',
                      value: _formatLatestEpisodeUpdate(summary),
                      highlightLabel: true,
                    ),
                    _LabeledValueRow(
                      label: '下次更新',
                      value: _formatNextEpisodeUpdate(summary),
                    ),
                    _LabeledValueRow(
                      label: '最近观看',
                      value: _formatWatchMoment(lastWatchedAt),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Text(
                          '已追 $watchedEpisodes / 已更 $updated / 共 $total',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: moduleTheme.secondaryTextColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        _BoundQuickActionButton(onPressed: onIncrement),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeekdayChipLabel extends StatelessWidget {
  const _WeekdayChipLabel({
    required this.label,
    required this.count,
    required this.dateLabel,
  });

  final String label;
  final int count;
  final String dateLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showBadge = count > 0;
    final badgeColor = theme.colorScheme.primary;
    final dateStyle = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      height: 1.1,
    );
    final weekdayStyle = theme.textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w600,
      height: 1.1,
    );
    final countStyle = theme.textTheme.labelSmall?.copyWith(
      color: badgeColor,
      fontWeight: FontWeight.w700,
      height: 1.0,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          dateLabel,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.fade,
          style: dateStyle,
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: weekdayStyle,
              ),
              if (showBadge) ...[
                const SizedBox(width: 1),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 1),
                Text('$count', style: countStyle),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CalendarItemCard extends StatelessWidget {
  const _CalendarItemCard({
    required this.item,
    required this.detail,
    required this.isBound,
    required this.isGallery,
    required this.watchedEpisodes,
    required this.releaseSummary,
    required this.airEndDate,
    required this.lastWatchedAt,
    required this.showRatings,
    required this.layout,
    required this.onTap,
    required this.onLongPress,
  });

  final BangumiCalendarItem item;
  final BangumiSubjectDetail? detail;
  final bool isBound;
  final bool isGallery;
  final int watchedEpisodes;
  final EpisodeReleaseSummary? releaseSummary;
  final String? airEndDate;
  final DateTime? lastWatchedAt;
  final bool showRatings;
  final _CalendarModuleLayout layout;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moduleTheme = theme.extension<ContentModuleThemeExtension>() ??
        ContentModuleThemeExtension.fromScheme(theme.colorScheme);
    final title = item.nameCn.isNotEmpty ? item.nameCn : item.name;
    final airDate = item.airDate.isNotEmpty ? item.airDate : '待定';
    final endDate = (airEndDate ?? '').trim();
    final airRangeText =
        endDate.isEmpty || endDate == airDate ? airDate : '$airDate ~ $endDate';
    final summary = releaseSummary ?? EpisodeReleaseSummary.empty;
    final updated = summary.updatedEpisodes;
    final total = _resolveTotalEpisodes(
      detail?.epsCount ?? item.epsCount,
      watchedEpisodes,
      updated,
    );
    final missingCount = max(0, updated - watchedEpisodes);
    final score = detail?.score ?? 0;
    final rank = detail?.rank;
    final hasRating = showRatings && (score > 0 || (rank != null && rank > 0));
    final sortedTags = [...(detail?.tagDetails ?? const <BangumiTag>[])]
      ..sort((a, b) => b.count.compareTo(a.count));
    final tagPool = sortedTags
        .map((tag) => tag.name)
        .where((name) => name.isNotEmpty)
        .take(isGallery ? 3 : 5)
        .toList();
    final compact = isGallery || layout.isNarrow;

    return Material(
      color: isBound
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.22)
          : moduleTheme.containerColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.block),
        side: BorderSide(
          color:
              isBound ? moduleTheme.hoverBorderColor : moduleTheme.borderColor,
          width: isBound ? 1.1 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: EdgeInsets.all(compact ? AppSpacing.md : AppSpacing.lg),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _CoverImage(
                        url: item.imageUrl,
                        width: layout.dayCoverWidth,
                        height: layout.dayCoverHeight,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    title,
                                    maxLines: compact ? 1 : 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: moduleTheme.primaryTextColor,
                                    ),
                                  ),
                                ),
                                if (isBound) ...[
                                  const SizedBox(width: AppSpacing.sm),
                                  _InfoChip(
                                    label: '已绑定',
                                    backgroundColor:
                                        moduleTheme.progressUpdatedColor,
                                    textColor: moduleTheme.primaryTextColor,
                                  ),
                                ],
                              ],
                            ),
                            if (hasRating) ...[
                              const SizedBox(height: AppSpacing.sm),
                              Wrap(
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.sm,
                                children: [
                                  if (score > 0)
                                    _InfoChip(
                                      label:
                                          'Bangumi ${score.toStringAsFixed(1)}',
                                      backgroundColor:
                                          moduleTheme.progressRemainingColor,
                                      textColor: moduleTheme.primaryTextColor,
                                    ),
                                  if (rank != null && rank > 0)
                                    _InfoChip(
                                      label: 'Rank #$rank',
                                      backgroundColor:
                                          moduleTheme.progressRemainingColor,
                                      textColor: moduleTheme.secondaryTextColor,
                                    ),
                                ],
                              ),
                            ],
                            const SizedBox(height: AppSpacing.sm),
                            _LabeledValueRow(label: '放送', value: airRangeText),
                            const SizedBox(height: AppSpacing.xs),
                            _LabeledValueRow(
                              label: '最近更新',
                              value: _formatLatestEpisodeUpdate(summary),
                              highlightLabel: true,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            _LabeledValueRow(
                              label: isBound ? '最近观看' : '下次更新',
                              value: isBound
                                  ? _formatWatchMoment(lastWatchedAt)
                                  : _formatNextEpisodeUpdate(summary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ProgressSegmentsBar(
                    watched: watchedEpisodes,
                    updated: updated,
                    total: total,
                    showWatched: isBound,
                    watchedColor: moduleTheme.progressWatchedColor,
                    updatedColor: moduleTheme.progressUpdatedColor,
                    remainingColor: moduleTheme.progressRemainingColor,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    isBound
                        ? '已追 $watchedEpisodes / 已更 $updated / 共 ${total > 0 ? total : '-'}'
                        : '已更 $updated / 共 ${total > 0 ? total : '-'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: moduleTheme.secondaryTextColor,
                    ),
                  ),
                  if (tagPool.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: tagPool
                          .map(
                            (tag) => _InfoChip(
                              label: tag,
                              backgroundColor:
                                  theme.colorScheme.surfaceContainerHighest,
                              textColor: moduleTheme.secondaryTextColor,
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  if (!compact && item.summary.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      item.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: moduleTheme.secondaryTextColor,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
              if (isBound && missingCount > 0)
                Positioned(
                  top: 0,
                  right: 0,
                  child: EpisodeBadge(count: missingCount),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CoverImage extends StatelessWidget {
  const _CoverImage({
    required this.url,
    this.width = 72,
    this.height = 96,
  });

  final String url;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    Widget buildFallback(IconData icon) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadius.row),
        ),
        child: Icon(icon, size: min(width, height) * 0.34),
      );
    }

    if (url.isEmpty) {
      return buildFallback(Icons.image);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.row),
      child: CachedNetworkImage(
        imageUrl: url,
        width: width,
        height: height,
        fit: BoxFit.cover,
        placeholder: (_, __) => buildFallback(Icons.image),
        errorWidget: (_, __, ___) => buildFallback(Icons.broken_image),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    this.compact = false,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.sm : AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: textColor,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _BoundQuickActionButton extends StatelessWidget {
  const _BoundQuickActionButton({
    required this.onPressed,
  });

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moduleTheme = theme.extension<ContentModuleThemeExtension>() ??
        ContentModuleThemeExtension.fromScheme(theme.colorScheme);
    final radius = BorderRadius.circular(AppRadius.pill);

    return Tooltip(
      message: '+1',
      child: Material(
        color: moduleTheme.progressRemainingColor,
        borderRadius: radius,
        child: InkWell(
          onTap: onPressed,
          borderRadius: radius,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              border: Border.all(color: moduleTheme.borderColor),
              borderRadius: radius,
            ),
            child: Text(
              '+1',
              style: theme.textTheme.labelMedium?.copyWith(
                color: moduleTheme.progressWatchedColor,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactUnreadBadge extends StatelessWidget {
  const _CompactUnreadBadge({
    required this.count,
    required this.backgroundColor,
    required this.textColor,
  });

  final int count;
  final Color backgroundColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final label = count > 99 ? '99+' : '$count';
    final circular = label.length == 1;

    return Container(
      constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
      padding: EdgeInsets.symmetric(horizontal: circular ? 0 : AppSpacing.sm),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circular ? null : BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: textColor,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
      ),
    );
  }
}

class _LabeledValueRow extends StatelessWidget {
  const _LabeledValueRow({
    required this.label,
    required this.value,
    this.highlightLabel = false,
  });

  final String label;
  final String value;
  final bool highlightLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moduleTheme = theme.extension<ContentModuleThemeExtension>() ??
        ContentModuleThemeExtension.fromScheme(theme.colorScheme);
    return Text.rich(
      TextSpan(
        style: theme.textTheme.bodySmall?.copyWith(
          color: moduleTheme.secondaryTextColor,
          height: 1.3,
        ),
        children: [
          TextSpan(
            text: '$label ',
            style: TextStyle(
              color: highlightLabel
                  ? moduleTheme.progressWatchedColor
                  : moduleTheme.secondaryTextColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              color: moduleTheme.primaryTextColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _CalendarModuleLayout {
  const _CalendarModuleLayout({
    required this.isWide,
    required this.isMedium,
    required this.isNarrow,
    required this.boundCardWidth,
    required this.boundCardHeight,
    required this.boundCoverWidth,
    required this.boundCoverHeight,
    required this.dayCoverWidth,
    required this.dayCoverHeight,
  });

  final bool isWide;
  final bool isMedium;
  final bool isNarrow;
  final double boundCardWidth;
  final double boundCardHeight;
  final double boundCoverWidth;
  final double boundCoverHeight;
  final double dayCoverWidth;
  final double dayCoverHeight;

  factory _CalendarModuleLayout.fromWidth(double width) {
    if (width >= 840) {
      return const _CalendarModuleLayout(
        isWide: true,
        isMedium: false,
        isNarrow: false,
        boundCardWidth: 352,
        boundCardHeight: 240,
        boundCoverWidth: 84,
        boundCoverHeight: 112,
        dayCoverWidth: 80,
        dayCoverHeight: 108,
      );
    }
    if (width >= 600) {
      return const _CalendarModuleLayout(
        isWide: false,
        isMedium: true,
        isNarrow: false,
        boundCardWidth: 320,
        boundCardHeight: 240,
        boundCoverWidth: 78,
        boundCoverHeight: 108,
        dayCoverWidth: 74,
        dayCoverHeight: 100,
      );
    }
    return const _CalendarModuleLayout(
      isWide: false,
      isMedium: false,
      isNarrow: true,
      boundCardWidth: 292,
      boundCardHeight: 240,
      boundCoverWidth: 72,
      boundCoverHeight: 98,
      dayCoverWidth: 68,
      dayCoverHeight: 92,
    );
  }
}

int _resolveTotalEpisodes(int baseTotal, int watched, int updated) {
  if (baseTotal > 0) return baseTotal;
  return max(1, max(watched, updated));
}

String _formatLatestEpisodeUpdate(EpisodeReleaseSummary summary) {
  final episode = summary.latestAiredEpisode;
  if (episode == null || episode <= 0) {
    return summary.nextEpisode == null ? '未放送' : '待更新';
  }
  final moment = _formatReleaseMoment(summary.latestAiredAt);
  return moment.isEmpty ? 'EP$episode' : 'EP$episode · $moment';
}

String _formatNextEpisodeUpdate(EpisodeReleaseSummary summary) {
  final nextEpisode = summary.nextEpisode;
  if (nextEpisode != null && nextEpisode > 0) {
    final moment = _formatReleaseMoment(summary.nextAiredAt);
    return moment.isEmpty ? 'EP$nextEpisode' : 'EP$nextEpisode · $moment';
  }
  final latest = summary.latestAiredEpisode;
  if (latest != null && latest > 0) {
    return '已更新至 EP$latest';
  }
  return '待定';
}

String _formatWeeklyUpdateLabel(DateTime? nextAiredAt, int fallbackWeekday) {
  final weekday = nextAiredAt?.weekday ?? fallbackWeekday;
  const weekdayLabels = <int, String>{
    DateTime.monday: '周一',
    DateTime.tuesday: '周二',
    DateTime.wednesday: '周三',
    DateTime.thursday: '周四',
    DateTime.friday: '周五',
    DateTime.saturday: '周六',
    DateTime.sunday: '周日',
  };
  final label = weekdayLabels[weekday];
  return label == null ? '' : '$label更新';
}

String _formatWatchMoment(DateTime? value) {
  if (value == null) return '-';
  final date =
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
  if (_hasTimePrecision(value)) {
    return '$date ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }
  return date;
}

String _formatReleaseMoment(DateTime? value) {
  if (value == null) return '';
  final date =
      '${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
  if (_hasTimePrecision(value)) {
    return '$date ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }
  return date;
}

bool _hasTimePrecision(DateTime value) {
  return value.hour != 0 ||
      value.minute != 0 ||
      value.second != 0 ||
      value.millisecond != 0 ||
      value.microsecond != 0;
}
