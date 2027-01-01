import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_services.dart';
import '../../../app/app_settings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/copy_text_feedback.dart';
import '../../../core/widgets/action_snack_bar.dart';
import '../../../core/widgets/app_state_view.dart';
import '../../../core/widgets/stale_cache_banner.dart';
import '../../../core/widgets/undo_snack_bar.dart';
import '../../../core/widgets/error_detail_dialog.dart';
import '../../../core/widgets/navigation_shell.dart';
import '../../../models/notion_models.dart';
import '../../../models/progress_segments.dart';
import '../providers/recommendation_view_model.dart';
import 'notion_detail_page.dart';
import 'recommendation_view.dart';

class RecommendationPage extends StatefulWidget {
  const RecommendationPage({super.key});

  @override
  State<RecommendationPage> createState() => _RecommendationPageState();
}

class _RecommendationPageState extends State<RecommendationPage> {
  late final RecommendationViewModel _viewModel;
  late final TextEditingController _notionSearchController;

  @override
  void initState() {
    super.initState();
    final services = context.read<AppServices>();
    _viewModel = RecommendationViewModel(
      notionApi: services.notionApi,
      bangumiApi: services.bangumiApi,
    );
    _notionSearchController = TextEditingController();
    _viewModel.load(context.read<AppSettings>());
  }

  @override
  void dispose() {
    _viewModel.dispose();
    _notionSearchController.dispose();
    super.dispose();
  }

  void _openNotionDetail(
    BuildContext context, {
    required DailyRecommendation recommendation,
    required String coverUrl,
    required String longReview,
    required List<String> tags,
    required double? bangumiScore,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NotionDetailPage(
          recommendation: recommendation,
          coverUrl: coverUrl,
          longReview: longReview,
          tags: tags,
          bangumiScore: bangumiScore,
        ),
      ),
    );
  }

  DailyRecommendation _buildRecommendationFromWatchEntry(
    NotionWatchEntry entry,
  ) {
    final bangumiId = entry.bangumiId?.trim();
    return DailyRecommendation(
      title: entry.title,
      yougnScore: null,
      bangumiScore: null,
      airDate: null,
      airEndDate: null,
      followDate: null,
      tags: const [],
      type: null,
      shortReview: null,
      longReview: null,
      cover: entry.coverUrl,
      contentCoverUrl: null,
      contentLongReview: null,
      bangumiId: bangumiId,
      subjectId: bangumiId,
      pageId: entry.id,
      pageUrl: entry.pageUrl,
      animationProduction: null,
      director: null,
      script: null,
      storyboard: null,
    );
  }

  void _openNotionDetailFromWatchEntry(
    BuildContext context,
    NotionWatchEntry entry,
  ) {
    final recommendation = _buildRecommendationFromWatchEntry(entry);
    _openNotionDetail(
      context,
      recommendation: recommendation,
      coverUrl: entry.coverUrl ?? '',
      longReview: '',
      tags: const [],
      bangumiScore: null,
    );
  }

  void _triggerNotionSearch(String keyword) {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入关键词')),
      );
      return;
    }
    Navigator.of(context).pushNamed(
      '/search',
      arguments: {
        'source': 'notion',
        'keyword': trimmed,
      },
    );
  }

  Future<void> _handleRecentIncrement(
    BuildContext context,
    RecommendationViewModel model,
    NotionWatchEntry entry,
  ) async {
    try {
      final result = await model.incrementRecentWatch(entry);
      if (result == null) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('未配置 Notion 追番字段')),
        );
        return;
      }
      if (!context.mounted) return;
      if (result.bangumiSyncError != null) {
        // Notion 已写入成功，只有 Bangumi 没跟上：说清哪一侧没同步，
        // 并且只重试这一侧，不会让进度再多加一次。
        showActionSnackBar(
          context,
          message: 'Notion 已 +1，Bangumi 没同步上',
          actionLabel: '重试同步',
          onAction: () => unawaited(
            _retryRecentBangumiSync(context, model, result),
          ),
        );
        return;
      }
      showUndoSnackBar(
        context,
        message: '已追集数 +1',
        actionLabel: '撤销',
        onUndo: () => unawaited(model.revertRecentWatch(result)),
      );
    } catch (_) {
      if (!context.mounted) return;
      // 抛到这里的是 Notion 侧失败：本地进度没动，可以安全重试。
      showActionSnackBar(
        context,
        message: 'Notion 写入失败，进度未更新',
        actionLabel: '重试',
        onAction: () => unawaited(
          _handleRecentIncrement(context, model, entry),
        ),
      );
    }
  }

  Future<void> _retryRecentBangumiSync(
    BuildContext context,
    RecommendationViewModel model,
    RecentWatchUpdateResult result,
  ) async {
    final synced = await model.retryBangumiSync(result);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          synced ? 'Bangumi 已同步' : 'Bangumi 仍然没同步上，请稍后再试',
        ),
      ),
    );
  }

  Future<void> _handleCopyTitle(BuildContext context, String title) {
    return copyTextWithFeedback(context, title);
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _viewModel,
      child: Consumer<RecommendationViewModel>(
        builder: (context, model, _) {
          return NavigationShell(
            title: '今日安利',
            selectedRoute: '/recommendation',
            child: Column(
              children: [
                if (model.staleCacheDate != null)
                  StaleCacheBanner(
                    cacheDate: model.staleCacheDate!,
                    onRefresh: () => model.load(
                      context.read<AppSettings>(),
                      forceRefresh: true,
                    ),
                  ),
                Expanded(child: _buildBody(context, model)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context, RecommendationViewModel model) {
    if (model.isLoading) {
      return const AppStateView.skeleton();
    }

    if (model.configurationMessage != null) {
      final route = model.configurationRoute;
      return AppStateView.message(
        icon: Icons.settings_suggest,
        title: model.configurationMessage!,
        actionLabel: route == '/mapping' ? '去映射配置' : '去设置',
        onAction: route == null
            ? null
            : () => Navigator.pushReplacementNamed(context, route),
      );
    }

    if (model.errorMessage != null) {
      return AppStateView.message(
        icon: Icons.error_outline,
        title: model.errorMessage!,
        actionLabel: '重试',
        onAction: model.isLoading
            ? null
            : () => model.load(
                  context.read<AppSettings>(),
                  forceRefresh: true,
                ),
        secondaryLabel: '查看详情',
        onSecondaryAction: (model.error != null && model.stackTrace != null)
            ? () => showDialog(
                  context: context,
                  builder: (context) => ErrorDetailDialog(
                    error: model.error!,
                    stackTrace: model.stackTrace!,
                  ),
                )
            : null,
      );
    }

    if (model.emptyMessage != null) {
      return AppStateView.message(
        icon: Icons.inbox_outlined,
        title: model.emptyMessage!,
        actionLabel: '刷新',
        onAction: model.isLoading
            ? null
            : () => model.load(
                  context.read<AppSettings>(),
                  forceRefresh: true,
                ),
      );
    }

    if (model.dailyCandidates.isEmpty || model.heroIndices.isEmpty) {
      return AppStateView.message(
        icon: Icons.inbox_outlined,
        title: '暂无推荐内容',
        actionLabel: '刷新',
        onAction: model.isLoading
            ? null
            : () => model.load(
                  context.read<AppSettings>(),
                  forceRefresh: true,
                ),
      );
    }

    final settings = context.watch<AppSettings>();
    final showRatings = settings.showRatings;
    final recommendation =
        model.recommendationForHero(0) ?? model.dailyCandidates.first;

    final subjectId = model.resolveSubjectId(recommendation);
    if (subjectId != null) {
      model.scheduleBangumiDetailLoad(subjectId);
    }
    if ((recommendation.longReview?.trim().isEmpty ?? true) ||
        (recommendation.cover?.trim().isEmpty ?? true)) {
      model.scheduleNotionContentLoad(recommendation.pageId);
    }

    final detail = model.detailFor(recommendation);
    final notionContent = model.notionContentFor(recommendation);
    final coverUrl =
        model.resolveCoverUrl(recommendation, detail, notionContent);
    final tags = model.resolveTags(recommendation, detail);
    final longReview = model.resolveLongReview(recommendation, notionContent);

    final bangumiScore = detail != null && detail.score > 0
        ? detail.score
        : recommendation.bangumiScore;
    final yougnRank = model.computeYougnRank(
      recommendation.yougnScore,
      bangumiScore,
    );
    final bangumiRank = detail?.rank;

    final currentBinLabel = recommendation.yougnScore == null
        ? null
        : model.scoreToBinLabel(recommendation.yougnScore!);

    // Prefetch recent caches used by the View.
    final recentReleaseSummaries = <int, EpisodeReleaseSummary>{};
    for (final entry in [...model.recentWatching, ...model.recentWatched]) {
      if ((entry.coverUrl?.trim().isEmpty ?? true)) {
        model.scheduleNotionContentLoad(entry.id);
      }
      final id = int.tryParse(entry.bangumiId ?? '');
      if (id == null) continue;
      model.scheduleBangumiDetailLoad(id);
      model.scheduleRecentLatestEpisodeLoad(id);
      recentReleaseSummaries[id] =
          model.releaseSummaryFor(id) ?? EpisodeReleaseSummary.empty;
    }

    final viewState = RecommendationViewState(
      showRatings: showRatings,
      recommendation: recommendation,
      coverUrl: coverUrl,
      longReview: longReview,
      tags: tags,
      bangumiScore: bangumiScore,
      yougnRank: yougnRank,
      bangumiRank: bangumiRank,
      showLongReview: model.showLongReview,
      isStatsLoading: model.isStatsLoading,
      scoreBins: model.scoreBins,
      scoreTotal: model.scoreTotal,
      currentScoreBinLabel: currentBinLabel,
      recentViewMode: settings.recentViewMode,
      isRecentLoading: model.isRecentLoading,
      recentMessage: model.recentMessage,
      recentWatching: model.recentWatching,
      recentWatched: model.recentWatched,
      bangumiDetailCache: model.bangumiDetailCache,
      notionContentCache: model.notionContentCache,
      recentReleaseSummaryCache: recentReleaseSummaries,
      notionSearchController: _notionSearchController,
    );

    final callbacks = RecommendationViewCallbacks(
      onOpenNotionDetail: () => _openNotionDetail(
        context,
        recommendation: recommendation,
        coverUrl: coverUrl,
        longReview: longReview,
        tags: recommendation.tags,
        bangumiScore: bangumiScore,
      ),
      onCopyRecommendationTitle: (title) =>
          unawaited(_handleCopyTitle(context, title)),
      onToggleLongReview: model.toggleLongReview,
      onNotionSearch: _triggerNotionSearch,
      onRecentViewModeChanged: settings.setRecentViewMode,
      onOpenRecentEntry: (entry) =>
          _openNotionDetailFromWatchEntry(context, entry),
      onCopyRecentTitle: (title) =>
          unawaited(_handleCopyTitle(context, title)),
      onIncrementRecentWatch: (entry) =>
          unawaited(_handleRecentIncrement(context, model, entry)),
    );

    return RecommendationView(state: viewState, callbacks: callbacks);
  }

}

