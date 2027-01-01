import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/content_module_theme_extension.dart';
import '../../../core/widgets/progress_segments_bar.dart';
import '../../../core/widgets/view_mode_toggle.dart';
import '../../../models/bangumi_models.dart';
import '../../../models/notion_models.dart';
import '../../../models/progress_segments.dart';
import '../providers/recommendation_view_model.dart';

String resolveRecentViewModeForWidth(String mode, double width) {
  switch (mode) {
    case 'gallery':
      return 'gallery';
    case 'list':
      return 'list';
    case 'auto':
    default:
      return 'list';
  }
}

class RecommendationViewState {
  const RecommendationViewState({
    required this.showRatings,
    required this.recommendation,
    required this.coverUrl,
    required this.longReview,
    required this.tags,
    required this.bangumiScore,
    required this.yougnRank,
    required this.bangumiRank,
    required this.showLongReview,
    required this.isStatsLoading,
    required this.scoreBins,
    required this.scoreTotal,
    required this.currentScoreBinLabel,
    required this.recentViewMode,
    required this.isRecentLoading,
    required this.recentMessage,
    required this.recentWatching,
    required this.recentWatched,
    required this.bangumiDetailCache,
    required this.notionContentCache,
    required this.recentReleaseSummaryCache,
    required this.notionSearchController,
  });

  final bool showRatings;
  final DailyRecommendation recommendation;
  final String coverUrl;
  final String longReview;
  final List<String> tags;
  final double? bangumiScore;
  final int? yougnRank;
  final int? bangumiRank;

  final bool showLongReview;
  final bool isStatsLoading;
  final List<RecommendationScoreBin> scoreBins;
  final int scoreTotal;
  final String? currentScoreBinLabel;

  final String recentViewMode;
  final bool isRecentLoading;
  final String? recentMessage;
  final List<NotionWatchEntry> recentWatching;
  final List<NotionWatchEntry> recentWatched;
  final Map<int, BangumiSubjectDetail> bangumiDetailCache;
  final Map<String, RecommendationNotionContent> notionContentCache;
  final Map<int, EpisodeReleaseSummary> recentReleaseSummaryCache;

  final TextEditingController notionSearchController;
}

class RecommendationViewCallbacks {
  const RecommendationViewCallbacks({
    required this.onOpenNotionDetail,
    required this.onCopyRecommendationTitle,
    required this.onToggleLongReview,
    required this.onNotionSearch,
    required this.onRecentViewModeChanged,
    required this.onOpenRecentEntry,
    required this.onCopyRecentTitle,
    required this.onIncrementRecentWatch,
  });

  final VoidCallback onOpenNotionDetail;
  final ValueChanged<String> onCopyRecommendationTitle;
  final VoidCallback onToggleLongReview;
  final ValueChanged<String> onNotionSearch;
  final ValueChanged<String> onRecentViewModeChanged;
  final ValueChanged<NotionWatchEntry> onOpenRecentEntry;
  final ValueChanged<String> onCopyRecentTitle;
  final ValueChanged<NotionWatchEntry> onIncrementRecentWatch;
}

class RecommendationView extends StatelessWidget {
  const RecommendationView({
    super.key,
    required this.state,
    required this.callbacks,
  });

  final RecommendationViewState state;
  final RecommendationViewCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isUltraWide = constraints.maxWidth >= 1200;
        final isMedium = constraints.maxWidth >= 900;

        final leftPanel = _buildLeftPanel(context, horizontal: isMedium);
        final rankCard =
            _buildRankCard(context, hint: isUltraWide ? null : '点击切换');
        final reviewCard =
            _buildLongReviewCard(context, hint: isUltraWide ? null : '点击切换');
        final rightPanel = isUltraWide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: rankCard),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(child: reviewCard),
                ],
              )
            : GestureDetector(
                onTap: callbacks.onToggleLongReview,
                child: AnimatedSwitcher(
                  duration: AppMotion.normal,
                  child: state.showLongReview
                      ? KeyedSubtree(
                          key: const ValueKey('review'),
                          child: reviewCard,
                        )
                      : KeyedSubtree(
                          key: const ValueKey('rank'),
                          child: rankCard,
                        ),
                ),
              );

        Widget heroContent;
        if (isMedium) {
          heroContent = IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 6, child: leftPanel),
                const SizedBox(width: AppSpacing.lg),
                Expanded(flex: 4, child: rightPanel),
              ],
            ),
          );
        } else {
          heroContent = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              leftPanel,
              const SizedBox(height: AppSpacing.lg),
              rightPanel,
            ],
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '今日安利',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: AppSpacing.md),
              _buildNotionSearchBar(context),
              const SizedBox(height: AppSpacing.lg),
              heroContent,
              const SizedBox(height: AppSpacing.card),
              _buildRecentSection(context),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNotionSearchBar(BuildContext context) {
    return _buildPanel(
      context,
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: state.notionSearchController,
              decoration: const InputDecoration(
                hintText: 'Notion 搜索',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onSubmitted: callbacks.onNotionSearch,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          FilledButton(
            onPressed: () => callbacks.onNotionSearch(
              state.notionSearchController.text,
            ),
            child: const Text('搜索'),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
    );
  }

  Widget _buildLeftPanel(BuildContext context, {required bool horizontal}) {
    final colorScheme = Theme.of(context).colorScheme;
    final coverUrl = state.coverUrl;

    final cover =
        _buildCoverImage(context, coverUrl: coverUrl, stretch: horizontal);
    final info = _buildInfoContent(context);

    final content = horizontal
        ? IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(flex: 4, child: cover),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  flex: 6,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: info,
                  ),
                ),
              ],
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cover,
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: info,
              ),
            ],
          );

    return Material(
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: callbacks.onOpenNotionDetail,
        onLongPress: () =>
            callbacks.onCopyRecommendationTitle(state.recommendation.title),
        child: content,
      ),
    );
  }

  Widget _buildCoverImage(
    BuildContext context, {
    required String coverUrl,
    required bool stretch,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final image = coverUrl.isEmpty
        ? Container(
            color: colorScheme.surfaceContainerHighest,
            child: const Center(child: Icon(Icons.image_outlined, size: 48)),
          )
        : Image.network(
            coverUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              color: colorScheme.surfaceContainerHighest,
              child: const Center(
                  child: Icon(Icons.broken_image_outlined, size: 48)),
            ),
          );

    final child = stretch
        ? SizedBox.expand(child: image)
        : AspectRatio(aspectRatio: 3 / 4, child: image);
    return child;
  }

  Widget _buildInfoContent(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final rec = state.recommendation;
    final title = rec.title;
    final shortReview = rec.shortReview?.trim() ?? '';
    final tags = state.tags;

    final yougnScore = rec.yougnScore;
    final bangumiScore = state.bangumiScore;
    final yougnRank = state.yougnRank;

    String rankText() {
      if (yougnRank == null) return '-';
      return '#$yougnRank';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (state.showRatings)
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              _pill(context, 'Yougn', yougnScore?.toStringAsFixed(1) ?? '-'),
              _pill(
                  context, 'Bangumi', bangumiScore?.toStringAsFixed(1) ?? '-'),
              _pill(context, 'Rank', rankText()),
            ],
          ),
        if (tags.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: tags.take(12).map((t) => _tag(context, t)).toList(),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Text(
          shortReview.isEmpty ? '暂无短评' : shortReview,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: shortReview.isEmpty
                    ? colorScheme.onSurfaceVariant
                    : colorScheme.onSurface,
                height: 1.6,
              ),
        ),
      ],
    );
  }

  Widget _pill(BuildContext context, String label, String value) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Text(
        '$label $value',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }

  Widget _tag(BuildContext context, String tag) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(tag, style: Theme.of(context).textTheme.labelSmall),
    );
  }

  Widget _buildRankCard(BuildContext context, {String? hint}) {
    final colorScheme = Theme.of(context).colorScheme;
    final total = state.scoreTotal;
    final bins = state.scoreBins;
    final maxCount = bins.fold<int>(0, (cur, bin) => max(cur, bin.count));

    Widget body;
    if (state.isStatsLoading) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (bins.isEmpty || total == 0) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
        child: Text(
          '暂无评分分布数据',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
        ),
      );
    } else {
      body = Column(
        children: bins.map((bin) {
          final isActive = state.currentScoreBinLabel != null &&
              bin.label == state.currentScoreBinLabel;
          return _buildScoreRow(
            context,
            bin: bin,
            total: total,
            maxCount: maxCount,
            highlight: isActive,
          );
        }).toList(),
      );
    }

    return _buildPanel(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPanelHeader(context, title: '排名分布', hint: hint),
          const SizedBox(height: AppSpacing.md),
          body,
        ],
      ),
    );
  }

  Widget _buildScoreRow(
    BuildContext context, {
    required RecommendationScoreBin bin,
    required int total,
    required int maxCount,
    required bool highlight,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final ratio = maxCount == 0 ? 0.0 : bin.count / maxCount;
    final percent = total == 0 ? 0.0 : (bin.count / total) * 100;
    final barColor = highlight ? colorScheme.primary : colorScheme.tertiary;
    final labelStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: highlight ? colorScheme.primary : colorScheme.onSurfaceVariant,
          fontWeight: highlight ? FontWeight.w600 : FontWeight.w400,
        );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          SizedBox(width: 60, child: Text(bin.label, style: labelStyle)),
          Expanded(
            child: Container(
              height: 8,
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: ratio == 0 ? 0 : ratio.clamp(0.05, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: 84,
            child: Text(
              total == 0
                  ? '-'
                  : '${percent.toStringAsFixed(1)}% / ${bin.count}',
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: highlight
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLongReviewCard(BuildContext context, {String? hint}) {
    final colorScheme = Theme.of(context).colorScheme;
    final trimmed = state.longReview.trim();
    final displayText =
        trimmed.isNotEmpty ? trimmed : (state.showLongReview ? '暂无长评' : '暂无长评');
    final textStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: trimmed.isNotEmpty
              ? colorScheme.onSurface
              : colorScheme.onSurfaceVariant,
          height: 1.6,
        );

    return _buildPanel(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPanelHeader(context, title: '长评', hint: hint),
          const SizedBox(height: AppSpacing.md),
          Text(displayText, style: textStyle),
        ],
      ),
    );
  }

  Widget _buildPanelHeader(
    BuildContext context, {
    required String title,
    String? hint,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const Spacer(),
        if (hint != null)
          Text(
            hint,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colorScheme.primary,
                ),
          ),
      ],
    );
  }

  Widget _buildPanel(
    BuildContext context,
    Widget child, {
    EdgeInsets? padding,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: padding ?? const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: child,
    );
  }

  Widget _buildRecentSection(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = _RecentModuleLayout.fromWidth(constraints.maxWidth);
        final viewMode = resolveRecentViewModeForWidth(
          state.recentViewMode,
          constraints.maxWidth,
        );

        return _buildPanel(
          context,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '最近观看',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const Spacer(),
                  ViewModeToggle(
                    mode: viewMode,
                    compact: true,
                    onChanged: callbacks.onRecentViewModeChanged,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  if (state.isRecentLoading)
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colorScheme.primary,
                      ),
                    ),
                ],
              ),
              if (state.recentMessage != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  state.recentMessage!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              _buildRecentRow(
                context,
                label: '在看',
                items: state.recentWatching,
                isWatching: true,
                viewMode: viewMode,
                layout: layout,
              ),
              const SizedBox(height: AppSpacing.lg),
              _buildRecentRow(
                context,
                label: '已看',
                items: state.recentWatched,
                isWatching: false,
                viewMode: viewMode,
                layout: layout,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRecentRow(
    BuildContext context, {
    required String label,
    required List<NotionWatchEntry> items,
    required bool isWatching,
    required String viewMode,
    required _RecentModuleLayout layout,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    if (items.isEmpty) {
      return Text(
        '$label：暂无数据',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (viewMode == 'list')
          Column(
            children: [
              for (final entry in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: _buildRecentCard(
                    context,
                    entry: entry,
                    isWatching: isWatching,
                    isList: true,
                    layout: layout,
                  ),
                ),
            ],
          )
        else
          SizedBox(
            height: layout.galleryHeight,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
              itemBuilder: (context, index) {
                final entry = items[index];
                return _buildRecentCard(
                  context,
                  entry: entry,
                  isWatching: isWatching,
                  isList: false,
                  layout: layout,
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildRecentCard(
    BuildContext context, {
    required NotionWatchEntry entry,
    required bool isWatching,
    required bool isList,
    required _RecentModuleLayout layout,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final moduleTheme = theme.extension<ContentModuleThemeExtension>() ??
        ContentModuleThemeExtension.fromScheme(colorScheme);
    final watched = entry.watchedEpisodes ?? 0;
    final subjectId = int.tryParse(entry.bangumiId ?? '');
    final detail =
        subjectId != null ? state.bangumiDetailCache[subjectId] : null;
    final summary = subjectId != null
        ? (state.recentReleaseSummaryCache[subjectId] ??
            EpisodeReleaseSummary.empty)
        : EpisodeReleaseSummary.empty;
    final updated = summary.updatedEpisodes;
    final total = _resolveRecentTotalEpisodes(
      detail?.epsCount ?? entry.totalEpisodes ?? 0,
      watched,
      updated,
    );
    final statusText = _resolveRecentStatus(
      isWatching: isWatching,
      watched: watched,
      total: total,
      summary: summary,
    );
    final latestText = _formatRecentLatest(summary);
    final lastWatchedText = _formatRecentMoment(entry.lastWatchedAt);
    final progressLabel = total > 0
        ? '已追 $watched / 已更 $updated / 共 $total'
        : '已追 $watched / 已更 $updated';
    final metaChips = <Widget>[
      if (state.showRatings && entry.yougnScore != null)
        _RecentChip(
          label: '悠gn ${entry.yougnScore!.toStringAsFixed(1)}',
          backgroundColor: moduleTheme.progressRemainingColor,
          textColor: moduleTheme.primaryTextColor,
        ),
      if (isWatching)
        _RecentChip(
          label: statusText,
          backgroundColor: moduleTheme.progressUpdatedColor,
          textColor: moduleTheme.primaryTextColor,
        ),
      if (entry.followDate != null)
        _RecentChip(
          label: '追番 ${_formatRecentDate(entry.followDate)}',
          backgroundColor: colorScheme.surfaceContainerHighest,
          textColor: moduleTheme.secondaryTextColor,
        ),
    ];

    final action = isWatching
        ? SizedBox(
            width: layout.actionSize,
            height: layout.actionSize,
            child: IconButton.filledTonal(
              tooltip: '+1',
              onPressed: () => callbacks.onIncrementRecentWatch(entry),
              icon: const Icon(Icons.add_rounded),
            ),
          )
        : _RecentChip(
            label: '已看完',
            backgroundColor: moduleTheme.progressUpdatedColor,
            textColor: moduleTheme.primaryTextColor,
          );

    Widget progressBlock() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '最近更新 $latestText',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: moduleTheme.primaryTextColor,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '最近观看 $lastWatchedText',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: moduleTheme.primaryTextColor,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ProgressSegmentsBar(
            watched: watched,
            updated: updated,
            total: total,
            watchedColor: moduleTheme.progressWatchedColor,
            updatedColor: moduleTheme.progressUpdatedColor,
            remainingColor: moduleTheme.progressRemainingColor,
            height: isList ? 10 : 8,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            progressLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              color: moduleTheme.secondaryTextColor,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (!isWatching && entry.lastWatchedAt != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              '最后观看 ${_formatRecentMoment(entry.lastWatchedAt)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: moduleTheme.secondaryTextColor,
              ),
            ),
          ],
        ],
      );
    }

    Widget titleBlock() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            entry.title,
            maxLines: isList && !layout.isNarrow ? 1 : 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: moduleTheme.primaryTextColor,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: metaChips,
          ),
        ],
      );
    }

    final surface = Material(
      color: moduleTheme.containerColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.block),
        side: BorderSide(color: moduleTheme.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => callbacks.onOpenRecentEntry(entry),
        onLongPress: () => callbacks.onCopyRecentTitle(entry.title),
        child: Padding(
          padding: layout.padding,
          child: isList
              ? layout.isNarrow
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildRecentCover(
                              context,
                              entry,
                              width: layout.coverWidth,
                              height: layout.coverHeight,
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(child: titleBlock()),
                            const SizedBox(width: AppSpacing.md),
                            action,
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        progressBlock(),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildRecentCover(
                          context,
                          entry,
                          width: layout.coverWidth,
                          height: layout.coverHeight,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(flex: 4, child: titleBlock()),
                        const SizedBox(width: AppSpacing.lg),
                        Expanded(flex: 5, child: progressBlock()),
                        const SizedBox(width: AppSpacing.lg),
                        SizedBox(
                          width: 72,
                          child: Align(
                            alignment: Alignment.topRight,
                            child: action,
                          ),
                        ),
                      ],
                    )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildRecentCover(
                          context,
                          entry,
                          width: layout.coverWidth,
                          height: layout.coverHeight,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(child: titleBlock()),
                        const SizedBox(width: AppSpacing.sm),
                        action,
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    progressBlock(),
                  ],
                ),
        ),
      ),
    );

    if (isList) return surface;
    return SizedBox(width: layout.galleryWidth, child: surface);
  }

  String _resolveRecentCoverUrl(NotionWatchEntry entry) {
    final direct = entry.coverUrl?.trim() ?? '';
    if (direct.isNotEmpty) return direct;

    final pageId = entry.id.trim();
    if (pageId.isNotEmpty) {
      final cached = state.notionContentCache[pageId]?.coverUrl?.trim() ?? '';
      if (cached.isNotEmpty) return cached;
    }

    final subjectId = int.tryParse(entry.bangumiId ?? '');
    if (subjectId != null) {
      final detailCover =
          state.bangumiDetailCache[subjectId]?.imageUrl.trim() ?? '';
      if (detailCover.isNotEmpty) return detailCover;
    }

    return '';
  }

  Widget _buildRecentCover(
    BuildContext context,
    NotionWatchEntry entry, {
    double width = 60,
    double height = 80,
  }) {
    final url = _resolveRecentCoverUrl(entry);
    final colorScheme = Theme.of(context).colorScheme;
    if (url.isEmpty) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.row),
        ),
        child: const Icon(Icons.image_outlined, size: 28),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.row),
      child: Image.network(
        url,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          width: width,
          height: height,
          color: colorScheme.surfaceContainerLow,
          child: const Icon(Icons.broken_image_outlined, size: 28),
        ),
      ),
    );
  }
}

class _RecentModuleLayout {
  const _RecentModuleLayout({
    required this.isNarrow,
    required this.coverWidth,
    required this.coverHeight,
    required this.actionSize,
    required this.galleryWidth,
    required this.galleryHeight,
    required this.padding,
  });

  final bool isNarrow;
  final double coverWidth;
  final double coverHeight;
  final double actionSize;
  final double galleryWidth;
  final double galleryHeight;
  final EdgeInsets padding;

  factory _RecentModuleLayout.fromWidth(double width) {
    if (width >= 840) {
      return const _RecentModuleLayout(
        isNarrow: false,
        coverWidth: 60,
        coverHeight: 80,
        actionSize: 40,
        galleryWidth: 320,
        galleryHeight: 236,
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      );
    }
    if (width >= 600) {
      return const _RecentModuleLayout(
        isNarrow: false,
        coverWidth: 58,
        coverHeight: 78,
        actionSize: 40,
        galleryWidth: 296,
        galleryHeight: 228,
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      );
    }
    return const _RecentModuleLayout(
      isNarrow: true,
      coverWidth: 56,
      coverHeight: 76,
      actionSize: 40,
      galleryWidth: 280,
      galleryHeight: 220,
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
    );
  }
}

class _RecentChip extends StatelessWidget {
  const _RecentChip({
    required this.label,
    required this.backgroundColor,
    required this.textColor,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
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

int _resolveRecentTotalEpisodes(int total, int watched, int updated) {
  if (total > 0) return total;
  return max(1, max(watched, updated));
}

String _resolveRecentStatus({
  required bool isWatching,
  required int watched,
  required int total,
  required EpisodeReleaseSummary summary,
}) {
  if (!isWatching) return '已看完';
  if (total > 0 && watched >= total) return '已看完';
  if (total > 0 && summary.updatedEpisodes >= total) return '已完结';
  if (summary.updatedEpisodes > 0) return '连载中';
  if (summary.nextEpisode != null) return '未放送';
  return '待更新';
}

String _formatRecentLatest(EpisodeReleaseSummary summary) {
  final latest = summary.latestAiredEpisode;
  if (latest == null || latest <= 0) {
    if (summary.nextEpisode != null) {
      final nextMoment = _formatRecentReleaseMoment(summary.nextAiredAt);
      return nextMoment.isEmpty
          ? 'EP${summary.nextEpisode}'
          : 'EP${summary.nextEpisode} · $nextMoment';
    }
    return '暂无';
  }
  final moment = _formatRecentReleaseMoment(summary.latestAiredAt);
  return moment.isEmpty ? 'EP$latest' : 'EP$latest · $moment';
}

String _formatRecentMoment(DateTime? value) {
  if (value == null) return '-';
  final date =
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
  if (_hasRecentTime(value)) {
    return '$date ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }
  return date;
}

String _formatRecentDate(DateTime? value) {
  if (value == null) return '-';
  return '${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}

String _formatRecentReleaseMoment(DateTime? value) {
  if (value == null) return '';
  final date =
      '${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
  if (_hasRecentTime(value)) {
    return '$date ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }
  return date;
}

bool _hasRecentTime(DateTime value) {
  return value.hour != 0 ||
      value.minute != 0 ||
      value.second != 0 ||
      value.millisecond != 0 ||
      value.microsecond != 0;
}
