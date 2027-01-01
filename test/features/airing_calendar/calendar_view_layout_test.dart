import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_utools/features/airing_calendar/presentation/calendar_view.dart';
import 'package:flutter_utools/models/bangumi_models.dart';
import 'package:flutter_utools/models/progress_segments.dart';

BangumiCalendarItem _buildItem(int id) {
  return BangumiCalendarItem(
    id: id,
    type: 2,
    name: 'Sample Title $id',
    nameCn: '示例条目 $id',
    summary: '这是一个用于布局测试的较长简介文本，用来覆盖卡片摘要区域。',
    imageUrl: '',
    airDate: '2026-03-09',
    airWeekday: 1,
    eps: 1,
    epsCount: 24,
  );
}

BangumiCalendarItem _buildLongTitleItem(int id) {
  return BangumiCalendarItem(
    id: id,
    type: 2,
    name: 'Very Long Sample Title $id',
    nameCn: '判处勇者刑 惩罚勇者9004队刑务纪录 特别篇 超长副标题',
    summary: '用于验证追番卡长标题场景不会挤压到底部进度区。',
    imageUrl: '',
    airDate: '2026-03-09',
    airWeekday: 1,
    eps: 1,
    epsCount: 24,
  );
}

BangumiSubjectDetail _buildDetail(int id) {
  return BangumiSubjectDetail(
    id: id,
    name: 'Sample Title $id',
    nameCn: '示例条目 $id',
    summary: 'summary',
    imageUrl: '',
    airDate: '2026-03-09',
    epsCount: 24,
    tags: const ['科幻', '战斗', '校园', '成长'],
    tagDetails: const [
      BangumiTag(name: '科幻', count: 50),
      BangumiTag(name: '战斗', count: 45),
      BangumiTag(name: '校园', count: 30),
      BangumiTag(name: '成长', count: 22),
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
}

CalendarViewState _buildState({
  String mode = 'gallery',
  bool withItems = true,
  List<BangumiCalendarItem>? boundItems,
  Map<int, int>? watchedEpisodes,
  Map<int, double?>? yougnScores,
  Map<int, DateTime?>? lastWatchedAt,
  Map<int, EpisodeReleaseSummary>? releaseSummaryCache,
}) {
  final items = [_buildItem(1), _buildItem(2), _buildItem(3)];
  final detailCache = {
    for (final item in items) item.id: _buildDetail(item.id),
  };

  return CalendarViewState(
    notionConfigured: true,
    showRatings: true,
    calendarViewMode: mode,
    selectedWeekday: 1,
    selectedWeekdayInfo: const BangumiCalendarWeekday(
      id: 1,
      en: 'Mon',
      cn: '周一',
      ja: '月',
    ),
    selectedItems: withItems ? items : const [],
    boundItems: boundItems ?? const [],
    boundIds: const {1, 2},
    weekdayBoundCounts: const {
      1: 12,
      2: 9,
      3: 8,
      4: 7,
      5: 6,
      6: 5,
      7: 4,
    },
    watchedEpisodes: watchedEpisodes ??
        const {
          1: 3,
          2: 5,
          3: 2,
        },
    yougnScores: yougnScores ?? const {},
    lastWatchedAt: lastWatchedAt ?? const {},
    detailCache: detailCache,
    releaseSummaryCache: releaseSummaryCache ??
        const {
          1: EpisodeReleaseSummary(
            latestAiredEpisode: 8,
            latestAiredAt: null,
            nextEpisode: 9,
            nextAiredAt: null,
          ),
          2: EpisodeReleaseSummary(
            latestAiredEpisode: 10,
            latestAiredAt: null,
            nextEpisode: 11,
            nextAiredAt: null,
          ),
          3: EpisodeReleaseSummary(
            latestAiredEpisode: 6,
            latestAiredAt: null,
            nextEpisode: 7,
            nextAiredAt: null,
          ),
        },
    airEndDateCache: const {
      1: '2026-09-01',
      2: '2026-09-01',
      3: '2026-09-01',
    },
  );
}

CalendarViewCallbacks _callbacks() {
  return CalendarViewCallbacks(
    onWeekdaySelected: (_) {},
    onCalendarViewModeChanged: (_) {},
    onTapSubject: (_) {},
    onCopyBoundSubjectTitle: (_) {},
    onCopyDaySubjectTitle: (_) {},
    onIncrementBoundSubject: (_) {},
  );
  testWidgets('day schedule card long press copies title', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() async => tester.binding.setSurfaceSize(null));

    String? copiedTitle;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarView(
            state: _buildState(mode: 'list'),
            callbacks: CalendarViewCallbacks(
              onWeekdaySelected: (_) {},
              onCalendarViewModeChanged: (_) {},
              onTapSubject: (_) {},
              onCopyBoundSubjectTitle: (_) {},
              onCopyDaySubjectTitle: (title) => copiedTitle = title,
              onIncrementBoundSubject: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.longPress(find.text('绀轰緥鏉＄洰 1').last);
    await tester.pump();
    expect(copiedTitle, '绀轰緥鏉＄洰 1');
  });
}

void main() {
  testWidgets('放送页概览条与两栏工作台同时在场', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() async => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarView(
            state: _buildState(
              mode: 'list',
              boundItems: [_buildItem(1)],
            ),
            callbacks: _callbacks(),
          ),
        ),
      ),
    );
    await tester.pump();

    // 概览条：今天要追 / 已在追 / 还没追完 / 已追集数
    expect(find.text('今天要追'), findsOneWidget);
    expect(find.text('已在追'), findsOneWidget);
    expect(find.text('还没追完'), findsOneWidget);
    expect(find.text('已追集数'), findsOneWidget);
    // 左栏今天要追的，右栏追番总览
    expect(find.textContaining('今天要追的'), findsOneWidget);
    expect(find.textContaining('追番总览'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('calendar view does not report overflow on gallery layout',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(980, 900));
    addTearDown(() async => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarView(
            state: _buildState(),
            callbacks: _callbacks(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('weekday chip does not overflow on narrow width', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() async => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarView(
            state: _buildState(mode: 'list', withItems: false),
            callbacks: _callbacks(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('bound card shows update-driven content without overflow',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() async => tester.binding.setSurfaceSize(null));

    final state = _buildState(
      mode: 'list',
      boundItems: [_buildItem(1)],
      watchedEpisodes: const {1: 6, 2: 5, 3: 2},
      lastWatchedAt: {
        1: DateTime.parse('2026-03-12T21:15:00'),
      },
      releaseSummaryCache: {
        1: EpisodeReleaseSummary(
          latestAiredEpisode: 8,
          latestAiredAt: null,
          nextEpisode: 9,
          nextAiredAt: DateTime(2026, 3, 19, 23, 30),
        ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarView(
            state: state,
            callbacks: _callbacks(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('最近更新'), findsWidgets);
    expect(find.textContaining('下次更新'), findsWidgets);
    expect(find.textContaining('看到'), findsWidgets);
    expect(find.textContaining('最近观看'), findsWidgets);
    expect(find.textContaining('周四更新'), findsWidgets);
    final cadenceDy = tester.getTopLeft(find.textContaining('周四更新').first).dy;
    final latestDy = tester.getTopLeft(find.textContaining('最近更新').first).dy;
    expect(cadenceDy, lessThan(latestDy));
    // 新排布里 +1 有三处：今天两条已绑定条目的行内按钮 + 右栏追番汇总那一条。
    expect(find.byTooltip('+1'), findsNWidgets(3));
    expect(find.textContaining('长按卡片 +1 并更新追番时间'), findsNothing);
    expect(find.textContaining('未看 1 集'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bound card handles long titles without overflow',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() async => tester.binding.setSurfaceSize(null));

    final state = _buildState(
      mode: 'list',
      boundItems: [_buildLongTitleItem(9)],
      watchedEpisodes: const {9: 9},
      yougnScores: const {9: 7.1},
      lastWatchedAt: {
        9: DateTime.parse('2026-03-12T21:48:00'),
      },
      releaseSummaryCache: const {
        9: EpisodeReleaseSummary(
          latestAiredEpisode: 10,
          latestAiredAt: null,
          nextEpisode: 11,
          nextAiredAt: null,
        ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarView(
            state: state,
            callbacks: _callbacks(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('判处勇者刑'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bound card long press copies title while +1 stays separate',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() async => tester.binding.setSurfaceSize(null));

    String? copiedTitle;
    int? incrementedId;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarView(
            state: _buildState(
              mode: 'list',
              withItems: false,
              boundItems: [_buildItem(1)],
            ),
            callbacks: CalendarViewCallbacks(
              onWeekdaySelected: (_) {},
              onCalendarViewModeChanged: (_) {},
              onTapSubject: (_) {},
              onCopyBoundSubjectTitle: (title) => copiedTitle = title,
              onCopyDaySubjectTitle: (_) {},
              onIncrementBoundSubject: (subjectId) => incrementedId = subjectId,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.longPress(find.text('示例条目 1'));
    await tester.pump();
    expect(copiedTitle, '示例条目 1');
    expect(incrementedId, isNull);

    await tester.tap(find.byTooltip('+1'));
    await tester.pump();
    expect(incrementedId, 1);
  });
}
