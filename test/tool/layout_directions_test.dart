import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_utools/app/app_settings.dart';
import 'package:flutter_utools/core/theme/app_tokens.dart';
import 'package:flutter_utools/core/theme/content_module_theme_extension.dart';
import 'package:flutter_utools/core/theme/kazumi_theme.dart';
import 'package:flutter_utools/core/widgets/episode_badge.dart';
import 'package:flutter_utools/core/widgets/navigation_shell.dart';
import 'package:flutter_utools/core/widgets/progress_segments_bar.dart';
import 'package:flutter_utools/features/airing_calendar/presentation/calendar_view.dart';
import 'package:flutter_utools/models/bangumi_models.dart';
import 'package:flutter_utools/models/progress_segments.dart';

/// 放送页「排布方向」同屏对比出图。
///
/// 现状：今天的条目竖排大卡片 + 绑定条横向轨道 + 星期切换，
/// 一屏看不全「今天该追什么、追到哪、要不要 +1」。
/// 这里出三张同尺寸的图供挑选：0 = 现状，A = 双栏工作台，B = 单栏紧凑清单。
/// 全部用同一份数据、同一套主题与共享组件，差别只在排布。

class _FakeSettings extends AppSettings {
  @override
  String get notionToken => 'notion-token';

  @override
  String get notionDatabaseId => '0123456789abcdef0123456789abcdef';

  @override
  String get bangumiAccessToken => 'bangumi-token';
}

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

/// 今天要追的条目（原型与现状共用同一份）。
class _Entry {
  const _Entry({
    required this.id,
    required this.title,
    required this.summary,
    required this.watched,
    required this.updated,
    required this.total,
    required this.score,
    required this.bound,
    required this.airTime,
  });

  final int id;
  final String title;
  final String summary;
  final int watched;
  final int updated;
  final int total;
  final double score;
  final bool bound;
  final String airTime;
}

const _entries = [
  _Entry(
    id: 1,
    title: '示例追番作品',
    summary: '这一季的节奏比上一季稳，画面稳定。',
    watched: 3,
    updated: 3,
    total: 24,
    score: 8.4,
    bound: true,
    airTime: '周五 21:48',
  ),
  _Entry(
    id: 2,
    title: '另一部作品',
    summary: '本周刚更新两集，剩下一集没追。',
    watched: 5,
    updated: 6,
    total: 12,
    score: 7.9,
    bound: true,
    airTime: '周五 22:10',
  ),
  _Entry(
    id: 3,
    title: '第三部作品',
    summary: '新追的一作，先把第一集看完。',
    watched: 0,
    updated: 2,
    total: 24,
    score: 8.1,
    bound: false,
    airTime: '周五 23:00',
  ),
  _Entry(
    id: 4,
    title: '第四部作品',
    summary: '这季已经追完，等下一季。',
    watched: 12,
    updated: 12,
    total: 12,
    score: 6.8,
    bound: true,
    airTime: '周六 10:00',
  ),
  _Entry(
    id: 5,
    title: '第五部作品',
    summary: '口碑不错的一作，还没开始追。',
    watched: 1,
    updated: 1,
    total: 12,
    score: 9.0,
    bound: false,
    airTime: '周六 12:30',
  ),
];

BangumiCalendarItem _item(_Entry e) => BangumiCalendarItem(
      id: e.id,
      type: 2,
      name: e.title,
      nameCn: e.title,
      summary: e.summary,
      imageUrl: '',
      airDate: '2026-03-09',
      airWeekday: 5,
      eps: e.updated,
      epsCount: e.total,
    );

BangumiSubjectDetail _detail(_Entry e) => BangumiSubjectDetail(
      id: e.id,
      name: e.title,
      nameCn: e.title,
      summary: e.summary,
      imageUrl: '',
      airDate: '2026-03-09',
      epsCount: e.total,
      tags: const ['科幻'],
      tagDetails: const [BangumiTag(name: '科幻', count: 50)],
      studio: '',
      director: '',
      script: '',
      storyboard: '',
      animationProduction: '',
      score: e.score,
      ratingTotal: 1000,
      ratingCount: const {},
      rank: 120,
      infoboxMap: const {},
    );

CalendarViewState _currentState() {
  final items = _entries.map(_item).toList();
  return CalendarViewState(
    notionConfigured: true,
    showRatings: true,
    calendarViewMode: 'list',
    selectedWeekday: 5,
    selectedWeekdayInfo: const BangumiCalendarWeekday(
      id: 5,
      en: 'Fri',
      cn: '周五',
      ja: '金',
    ),
    selectedItems: items,
    boundItems: _entries.where((e) => e.bound).map(_item).toList(),
    boundIds: {1, 2, 4},
    weekdayBoundCounts: const {5: 3},
    watchedEpisodes: {for (final e in _entries) e.id: e.watched},
    yougnScores: {for (final e in _entries) e.id: e.score},
    lastWatchedAt: const {},
    detailCache: {for (final e in _entries) e.id: _detail(e)},
    releaseSummaryCache: const {},
    airEndDateCache: const {},
  );
}

CalendarViewCallbacks _callbacks() => CalendarViewCallbacks(
      onWeekdaySelected: (_) {},
      onCalendarViewModeChanged: (_) {},
      onTapSubject: (_) {},
      onCopyBoundSubjectTitle: (_) {},
      onCopyDaySubjectTitle: (_) {},
      onIncrementBoundSubject: (_) {},
    );

// ---------------------------------------------------------------- 通用零件

class _Cover extends StatelessWidget {
  const _Cover({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Icon(
        Icons.image,
        size: width * 0.4,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _PlusOneButton extends StatelessWidget {
  const _PlusOneButton();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moduleTheme =
        theme.extension<ContentModuleThemeExtension>() ??
            ContentModuleThemeExtension.fromScheme(theme.colorScheme);
    return Material(
      color: moduleTheme.progressRemainingColor,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: InkWell(
        onTap: () {},
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            border: Border.all(color: moduleTheme.borderColor),
            borderRadius: BorderRadius.circular(AppRadius.pill),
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
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, {this.tone = _ChipTone.neutral});

  final String text;
  final _ChipTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moduleTheme =
        theme.extension<ContentModuleThemeExtension>() ??
            ContentModuleThemeExtension.fromScheme(theme.colorScheme);
    final (bg, fg) = switch (tone) {
      _ChipTone.neutral => (
          theme.colorScheme.surfaceContainerHighest,
          theme.colorScheme.onSurfaceVariant,
        ),
      _ChipTone.bound => (
          moduleTheme.progressRemainingColor,
          moduleTheme.primaryTextColor,
        ),
      _ChipTone.score => (
          moduleTheme.progressUpdatedColor,
          moduleTheme.primaryTextColor,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

enum _ChipTone { neutral, bound, score }

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label});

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

// ---------------------------------------------------------------- 方向 A

class _WorkbenchLayout extends StatelessWidget {
  const _WorkbenchLayout();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moduleTheme =
        theme.extension<ContentModuleThemeExtension>() ??
            ContentModuleThemeExtension.fromScheme(theme.colorScheme);
    final watchedTotal =
        _entries.fold<int>(0, (sum, e) => sum + e.watched);
    final episodeTotal =
        _entries.fold<int>(0, (sum, e) => sum + e.total);
    final pending = _entries.where((e) => e.updated < e.total).length;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 概览条：今天有几部、追了几部、还差几集
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Row(
              children: [
                const _StatTile(value: '5', label: '今天要追'),
                const SizedBox(width: AppSpacing.xl),
                const _StatTile(value: '3', label: '已在追'),
                const SizedBox(width: AppSpacing.xl),
                _StatTile(value: '$pending', label: '还没追完'),
                const SizedBox(width: AppSpacing.xl),
                _StatTile(value: '$watchedTotal/$episodeTotal', label: '已追集数'),
                const Spacer(),
                const _Chip('最近更新 21:48'),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '今天要追的',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Expanded(
                        child: ListView.separated(
                          itemCount: _entries.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) =>
                              _WorkbenchRow(entry: _entries[index]),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '追番总览',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: moduleTheme.containerColor,
                          borderRadius: BorderRadius.circular(AppRadius.card),
                          border: Border.all(color: moduleTheme.borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '各作品进度',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: moduleTheme.secondaryTextColor,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            for (final e in _entries) ...[
                              Row(
                                children: [
                                  SizedBox(
                                    width: 96,
                                    child: Text(
                                      e.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall,
                                    ),
                                  ),
                                  Expanded(
                                    child: ProgressSegmentsBar(
                                      watched: e.watched,
                                      updated: e.updated,
                                      total: e.total,
                                      height: 8,
                                      watchedColor:
                                          moduleTheme.progressWatchedColor,
                                      updatedColor:
                                          moduleTheme.progressUpdatedColor,
                                      remainingColor:
                                          moduleTheme.progressRemainingColor,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Text(
                                    '${e.updated}/${e.total}',
                                    style:
                                        theme.textTheme.labelSmall?.copyWith(
                                      color: moduleTheme.secondaryTextColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        '最近更新',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      for (final e in _entries.take(3))
                        Padding(
                          padding: const EdgeInsets.only(
                            bottom: AppSpacing.sm,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_circle,
                                size: 16,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  e.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                              Text(
                                e.airTime,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkbenchRow extends StatelessWidget {
  const _WorkbenchRow({required this.entry});

  final _Entry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moduleTheme =
        theme.extension<ContentModuleThemeExtension>() ??
            ContentModuleThemeExtension.fromScheme(theme.colorScheme);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: entry.bound
            ? theme.colorScheme.primaryContainer.withValues(alpha: 0.22)
            : moduleTheme.containerColor,
        borderRadius: BorderRadius.circular(AppRadius.block),
        border: Border.all(color: moduleTheme.borderColor),
      ),
      child: Row(
        children: [
          const _Cover(width: 48, height: 64),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: moduleTheme.primaryTextColor,
                        ),
                      ),
                    ),
                    _Chip('悠gn ${entry.score.toStringAsFixed(1)}',
                        tone: _ChipTone.score),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                ProgressSegmentsBar(
                  watched: entry.watched,
                  updated: entry.updated,
                  total: entry.total,
                  height: 8,
                  watchedColor: moduleTheme.progressWatchedColor,
                  updatedColor: moduleTheme.progressUpdatedColor,
                  remainingColor: moduleTheme.progressRemainingColor,
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Text(
                      '已追 ${entry.updated} / 共 ${entry.total}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: moduleTheme.secondaryTextColor,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    if (entry.bound) const _Chip('已绑定', tone: _ChipTone.bound),
                    const Spacer(),
                    Text(
                      entry.airTime,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: moduleTheme.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          const _PlusOneButton(),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 方向 B

class _CompactLayout extends StatelessWidget {
  const _CompactLayout();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pending = _entries.where((e) => e.updated < e.total).toList();
    final done = _entries.where((e) => e.updated >= e.total).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 粘性概览条
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            border: Border(
              bottom: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: Row(
            children: [
              Text(
                '今天 5 部要追',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Text(
                '还没追完 ${pending.length} · 已追完 ${done.length}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              const _Chip('最近更新 21:48'),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              for (final e in pending) ...[
                _CompactRow(entry: e),
                const SizedBox(height: AppSpacing.sm),
              ],
              const SizedBox(height: AppSpacing.md),
              Text(
                '追完了',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final e in done) ...[
                _CompactRow(entry: e),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CompactRow extends StatelessWidget {
  const _CompactRow({required this.entry});

  final _Entry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moduleTheme =
        theme.extension<ContentModuleThemeExtension>() ??
            ContentModuleThemeExtension.fromScheme(theme.colorScheme);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.block),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '${entry.id}',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '已追 ${entry.updated}/${entry.total}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: moduleTheme.secondaryTextColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _Chip('悠gn ${entry.score.toStringAsFixed(1)}',
                        tone: _ChipTone.score),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                ProgressSegmentsBar(
                  watched: entry.watched,
                  updated: entry.updated,
                  total: entry.total,
                  height: 6,
                  watchedColor: moduleTheme.progressWatchedColor,
                  updatedColor: moduleTheme.progressUpdatedColor,
                  remainingColor: moduleTheme.progressRemainingColor,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          const _PlusOneButton(),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 出图

Future<void> _writeShot(WidgetTester tester, String path) async {
  final element = find.byType(MaterialApp).evaluate().first;
  final imageFuture = captureImage(element);
  await tester.runAsync(() async {
    final image = await imageFuture;
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File(path);
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(data!.buffer.asUint8List());
    image.dispose();
  });
}

Widget _shell(Widget child) {
  return ChangeNotifierProvider<AppSettings>.value(
    value: _FakeSettings(),
    child: MaterialApp(
      theme: _theme(),
      debugShowCheckedModeBanner: false,
      home: NavigationShell(
        title: '放送',
        selectedRoute: '/calendar',
        child: child,
      ),
    ),
  );
}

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

  testWidgets('方向 0：现状', (tester) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _shell(
        CalendarView(state: _currentState(), callbacks: _callbacks()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await _writeShot(tester, 'test/tool/out/layout_0_current.png');
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('方向 A：双栏工作台', (tester) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_shell(const _WorkbenchLayout()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await _writeShot(tester, 'test/tool/out/layout_a_workbench.png');
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('方向 B：单栏紧凑清单', (tester) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_shell(const _CompactLayout()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await _writeShot(tester, 'test/tool/out/layout_b_compact.png');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
