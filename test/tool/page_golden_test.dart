import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_utools/core/theme/kazumi_theme.dart';
import 'package:flutter_utools/features/airing_calendar/presentation/calendar_view.dart';
import 'package:flutter_utools/features/dashboard/presentation/recommendation_view.dart';
import 'package:flutter_utools/features/dashboard/providers/recommendation_view_model.dart';
import 'package:flutter_utools/models/bangumi_models.dart';
import 'package:flutter_utools/models/notion_models.dart';
import 'package:flutter_utools/models/progress_segments.dart';

/// 页面级出图基线：放送页与今日安利页（View 层，不触网）。
///
/// 用固定数据把两个主页面渲染成 PNG，作为重构前后的对照基准。
Future<void> loadFonts(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    final bytes = await File(p).readAsBytes();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

ThemeData _theme() {
  final seed = KazumiTheme.seeds.first;
  final scheme = KazumiTheme.buildScheme(
    brightness: Brightness.light,
    seedColor: seed.color,
  );
  final base = KazumiTheme.light(scheme: scheme, useSystemFont: true);
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
  );
}

BangumiCalendarItem _item(int id) => BangumiCalendarItem(
      id: id,
      type: 2,
      name: 'Sample Title $id',
      nameCn: '示例条目 $id',
      summary: '用于页面级出图的简介文本。',
      imageUrl: '',
      airDate: '2026-03-09',
      airWeekday: 1,
      eps: 1,
      epsCount: 24,
    );

BangumiSubjectDetail _detail(int id) => BangumiSubjectDetail(
      id: id,
      name: 'Sample Title $id',
      nameCn: '示例条目 $id',
      summary: 'summary',
      imageUrl: '',
      airDate: '2026-03-09',
      epsCount: 24,
      tags: const ['科幻', '校园'],
      tagDetails: const [
        BangumiTag(name: '科幻', count: 50),
        BangumiTag(name: '校园', count: 30),
      ],
      studio: '',
      director: '',
      script: '',
      storyboard: '',
      animationProduction: '',
      score: 8.4,
      ratingTotal: 1000,
      ratingCount: const {},
      rank: 120,
      infoboxMap: const {},
    );

CalendarViewState _calendarState() {
  final items = [_item(1), _item(2), _item(3)];
  return CalendarViewState(
    notionConfigured: true,
    showRatings: true,
    calendarViewMode: 'gallery',
    selectedWeekday: 1,
    selectedWeekdayInfo: const BangumiCalendarWeekday(
      id: 1,
      en: 'Mon',
      cn: '周一',
      ja: '月',
    ),
    selectedItems: items,
    boundItems: const [],
    boundIds: const {1, 2},
    weekdayBoundCounts: const {1: 12, 2: 9, 3: 8},
    watchedEpisodes: const {1: 3, 2: 5, 3: 2},
    yougnScores: const {1: 8.4},
    lastWatchedAt: const {},
    detailCache: {for (final item in items) item.id: _detail(item.id)},
    releaseSummaryCache: const {},
    airEndDateCache: const {1: '2026-09-01', 2: '2026-09-01', 3: '2026-09-01'},
  );
}

CalendarViewCallbacks _calendarCallbacks() => CalendarViewCallbacks(
      onWeekdaySelected: (_) {},
      onCalendarViewModeChanged: (_) {},
      onTapSubject: (_) {},
      onCopyBoundSubjectTitle: (_) {},
      onCopyDaySubjectTitle: (_) {},
      onIncrementBoundSubject: (_) {},
    );

RecommendationViewState _recommendationState(TextEditingController controller) {
  return RecommendationViewState(
    showRatings: true,
    recommendation: const DailyRecommendation(
      title: '示例推荐作品',
      yougnScore: 8.7,
      bangumiScore: 7.9,
      airDate: null,
      airEndDate: null,
      followDate: null,
      tags: ['科幻', '校园'],
      type: null,
      shortReview: '简短评语',
      longReview: '较长评语，用于页面级出图。',
      cover: null,
      contentCoverUrl: null,
      contentLongReview: null,
      bangumiId: null,
      subjectId: null,
      pageId: null,
      pageUrl: null,
      animationProduction: null,
      director: null,
      script: null,
      storyboard: null,
    ),
    coverUrl: '',
    longReview: '较长评语，用于页面级出图。',
    tags: const ['科幻', '校园'],
    bangumiScore: 7.9,
    yougnRank: 12,
    bangumiRank: 88,
    showLongReview: true,
    isStatsLoading: false,
    scoreBins: const [
      RecommendationScoreBin(label: '9-10', count: 4),
      RecommendationScoreBin(label: '8-9', count: 9),
      RecommendationScoreBin(label: '7-8', count: 12),
    ],
    scoreTotal: 25,
    currentScoreBinLabel: null,
    recentViewMode: 'auto',
    isRecentLoading: false,
    recentMessage: null,
    recentWatching: const [
      NotionWatchEntry(
        id: 'watching-1',
        title: '在看作品',
        bangumiId: '101',
        watchedEpisodes: 6,
        totalEpisodes: 12,
      ),
    ],
    recentWatched: const [],
    bangumiDetailCache: const {},
    notionContentCache: const {},
    recentReleaseSummaryCache: const {},
    notionSearchController: controller,
  );
}

RecommendationViewCallbacks _recommendationCallbacks() =>
    RecommendationViewCallbacks(
      onOpenNotionDetail: () {},
      onCopyRecommendationTitle: (_) {},
      onToggleLongReview: () {},
      onNotionSearch: (_) {},
      onRecentViewModeChanged: (_) {},
      onOpenRecentEntry: (_) {},
      onCopyRecentTitle: (_) {},
      onIncrementRecentWatch: (_) {},
    );

void main() {
  setUpAll(() async {
    await loadFonts('Roboto', [
      '/home/user/.local/share/fonts/truetype/noto/NotoSansSC-Regular.ttf',
      '/home/user/.local/share/fonts/truetype/dejavu/DejaVuSans.ttf',
    ]);
    await loadFonts('MaterialIcons', [
      '/home/user/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);
  });

  testWidgets('放送页 baseline', (tester) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        home: Scaffold(
          body: CalendarView(
            state: _calendarState(),
            callbacks: _calendarCallbacks(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('page_calendar.png'),
    );
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('今日安利页 baseline', (tester) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        home: Scaffold(
          body: RecommendationView(
            state: _recommendationState(controller),
            callbacks: _recommendationCallbacks(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('page_recommendation.png'),
    );
  }, timeout: const Timeout(Duration(minutes: 2)));
}
