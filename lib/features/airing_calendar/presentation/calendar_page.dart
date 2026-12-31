import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_services.dart';
import '../../../app/app_settings.dart';
import '../../../core/utils/copy_text_feedback.dart';
import '../../../core/widgets/app_state_view.dart';
import '../../../core/widgets/navigation_shell.dart';
import '../../../core/widgets/action_snack_bar.dart';
import '../../../core/widgets/undo_snack_bar.dart';
import '../../../models/bangumi_models.dart';
import '../../detail/presentation/detail_page.dart';
import '../providers/calendar_view_model.dart';
import 'calendar_view.dart';

class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => CalendarViewModel(
        bangumiApi: context.read<AppServices>().bangumiApi,
        notionApi: context.read<AppServices>().notionApi,
      )..load(context.read<AppSettings>()),
      child: const _CalendarPageBody(),
    );
  }
}

class _CalendarPageBody extends StatelessWidget {
  const _CalendarPageBody();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettings>();
    return Consumer<CalendarViewModel>(
      builder: (context, model, _) {
        return NavigationShell(
          title: '放送',
          selectedRoute: '/calendar',
          actions: [
            IconButton(
              tooltip: '刷新',
              onPressed: model.isLoading
                  ? null
                  : () => model.load(settings, forceRefresh: true),
              icon: const Icon(Icons.refresh),
            ),
          ],
          child: _buildBody(context, model, settings),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    CalendarViewModel model,
    AppSettings settings,
  ) {
    if (model.isLoading) {
      return const AppStateView.skeleton();
    }

    if (model.errorMessage != null) {
      return AppStateView.message(
        icon: Icons.error_outline,
        title: model.errorMessage!,
        actionLabel: '重试',
        onAction: () => model.load(settings, forceRefresh: true),
      );
    }

    if (model.days.isEmpty) {
      return AppStateView.message(
        icon: Icons.inbox_outlined,
        title: '暂无放送数据',
        actionLabel: '刷新',
        onAction: () => model.load(settings, forceRefresh: true),
      );
    }

    final selectedDay = model.days.firstWhere(
      (day) =>
          model.normalizeWeekdayId(day.weekday.id) == model.selectedWeekday,
      orElse: () => const BangumiCalendarDay(
        weekday: BangumiCalendarWeekday(id: 0, en: '', cn: '', ja: ''),
        items: [],
      ),
    );
    final selectedItems =
        model.weekdayItems[model.selectedWeekday] ?? selectedDay.items;

    // Prefetch: avoid calling viewModel methods from the View layer.
    for (final item in selectedItems) {
      model.scheduleDetailLoad(item.id);
      model.scheduleLatestEpisodeLoad(item.id);
      model.scheduleAirEndDateLoad(
        item.id,
        totalEpisodes: model.detailCache[item.id]?.epsCount ?? item.epsCount,
      );
    }
    for (final item in model.boundItems) {
      model.scheduleDetailLoad(item.id);
      model.scheduleLatestEpisodeLoad(item.id);
    }

    final viewState = CalendarViewState(
      notionConfigured: model.notionConfigured,
      showRatings: settings.showRatings,
      calendarViewMode: settings.calendarViewMode,
      selectedWeekday: model.selectedWeekday,
      selectedWeekdayInfo: selectedDay.weekday,
      selectedItems: selectedItems,
      boundItems: model.boundItems,
      boundIds: model.boundIds,
      weekdayBoundCounts: model.weekdayBoundCounts,
      watchedEpisodes: model.watchedEpisodes,
      yougnScores: model.yougnScores,
      lastWatchedAt: model.lastWatchedAt,
      detailCache: model.detailCache,
      releaseSummaryCache: model.releaseSummaryCache,
      airEndDateCache: model.airEndDateCache,
    );

    final callbacks = CalendarViewCallbacks(
      onWeekdaySelected: model.selectWeekday,
      onCalendarViewModeChanged: settings.setCalendarViewMode,
      onTapSubject: (subjectId) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DetailPage(subjectId: subjectId),
          ),
        );
      },
      onCopyBoundSubjectTitle: (title) =>
          unawaited(_handleCopyTitle(context, title)),
      onCopyDaySubjectTitle: (title) =>
          unawaited(_handleCopyTitle(context, title)),
      onIncrementBoundSubject: (subjectId) =>
          unawaited(_handleIncrement(context, model, subjectId)),
    );

    return CalendarView(state: viewState, callbacks: callbacks);
  }

  Future<void> _handleIncrement(
    BuildContext context,
    CalendarViewModel model,
    int subjectId,
  ) async {
    try {
      final result = await model.incrementWatchedEpisodes(subjectId);
      if (!context.mounted) return;
      if (result == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('未配置 Notion 追番字段，或该条目还没绑定到 Notion'),
          ),
        );
        return;
      }
      if (result.bangumiSyncError != null) {
        // Notion 已写入成功，只有 Bangumi 没跟上：说清哪一侧没同步，
        // 并且只重试这一侧，不会让进度再多加一次。
        showActionSnackBar(
          context,
          message: 'Notion 已 +1，Bangumi 没同步上',
          actionLabel: '重试同步',
          onAction: () => unawaited(_retryBangumiSync(context, model, result)),
        );
        return;
      }
      showUndoSnackBar(
        context,
        message: '已追集数 +1',
        actionLabel: '撤销',
        onUndo: () => unawaited(model.revertWatchedEpisodes(result)),
      );
    } catch (_) {
      if (!context.mounted) return;
      // 抛到这里的是 Notion 侧失败：本地进度没动，可以安全重试。
      showActionSnackBar(
        context,
        message: 'Notion 写入失败，进度未更新',
        actionLabel: '重试',
        onAction: () => unawaited(_handleIncrement(context, model, subjectId)),
      );
    }
  }

  Future<void> _retryBangumiSync(
    BuildContext context,
    CalendarViewModel model,
    WatchUpdateResult result,
  ) async {
    final synced = await model.retryBangumiSync(result);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(synced ? 'Bangumi 已同步' : 'Bangumi 仍然没同步上，请稍后再试'),
      ),
    );
  }

  Future<void> _handleCopyTitle(BuildContext context, String title) {
    return copyTextWithFeedback(context, title);
  }
}
