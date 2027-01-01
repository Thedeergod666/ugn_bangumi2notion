import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_utools/app/app_services.dart';
import 'package:flutter_utools/app/app_settings.dart';
import 'package:flutter_utools/core/database/settings_storage.dart';
import 'package:flutter_utools/core/theme/kazumi_theme.dart';
import 'package:flutter_utools/core/utils/logging.dart';
import 'package:flutter_utools/features/airing_calendar/presentation/calendar_page.dart';
import 'package:flutter_utools/features/dashboard/presentation/recommendation_page.dart';
import 'package:flutter_utools/features/settings/presentation/sub_pages/appearance_settings_view.dart';
import 'package:flutter_utools/features/settings/presentation/sub_pages/batch_import_view.dart';
import 'package:flutter_utools/features/settings/presentation/sub_pages/error_log_view.dart';
import 'package:flutter_utools/features/settings/presentation/sub_pages/widgets/batch_import_left_pane.dart';
import 'package:flutter_utools/features/settings/presentation/sub_pages/widgets/batch_import_right_pane.dart';
import 'package:flutter_utools/features/settings/presentation/sub_pages/mapping_view.dart';
import 'package:flutter_utools/features/settings/presentation/sub_pages/widgets/mapping_card_mobile.dart';
import 'package:flutter_utools/features/settings/providers/batch_binding_ui_models.dart';
import 'package:flutter_utools/features/settings/providers/batch_import_view_model.dart';
import 'package:flutter_utools/features/settings/providers/mapping_view_model.dart';
import 'package:flutter_utools/models/bangumi_models.dart';
import 'package:flutter_utools/models/mapping_config.dart';
import 'package:flutter_utools/models/mapping_schema.dart';
import 'package:flutter_utools/models/notion_models.dart';

/// 真实页面的出图脚本（View 层出图之外的第二层基线）。
///
/// 这里渲染的是真正的 [CalendarPage] / [RecommendationPage]：带 Provider、带网络请求。
/// 网络请求由 [_fakeClient] 挡掉（Bangumi 与 Notion 都返回固定数据），所以出图不触网、
/// 结果稳定可复现。产物写到 test/tool/out/，用于人工看图和重构前后对照。
///
/// 注意：页面里会出现"今天"的日期与星期，所以产物是**当天的快照**，
/// 不是逐像素的回归基线；逐像素回归基线在 page_golden_test.dart（View 层）。

const _notionDatabaseId = '0123456789abcdef0123456789abcdef';
const _notionPageId = 'fedcba9876543210fedcba9876543210';

class _FakeSettings extends AppSettings {
  @override
  String get notionToken => 'notion-token';

  @override
  String get notionDatabaseId => _notionDatabaseId;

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

Map<String, dynamic> _notionSchema() {
  Map<String, dynamic> entry(String type) => {
        'id': 'p',
        'type': type,
        type: type == 'multi_select' || type == 'rich_text' ? [] : {},
      };
  return {
    '标题': entry('title'),
    '悠gn评分': entry('number'),
    'Bangumi评分': entry('number'),
    '封面': entry('url'),
    '标签': entry('multi_select'),
    '类型': entry('select'),
    '放送日期': entry('date'),
    '短评': entry('rich_text'),
    '长评': entry('rich_text'),
    'Bangumi ID': entry('number'),
    '条目 ID': entry('rich_text'),
    '已追集数': entry('number'),
    '总集数': entry('number'),
    '最后观看时间': entry('date'),
    '关注日期': entry('date'),
    '状态': entry('select'),
  };
}

Map<String, dynamic> _notionPage({
  required String id,
  required String title,
  required double yougnScore,
  required double bangumiScore,
  int? bangumiId,
  int? watchedEpisodes,
  int? totalEpisodes,
  String? lastWatchedAt,
}) {
  return {
    'id': id,
    'url': 'https://www.notion.so/$id',
    'properties': {
      '标题': {
        'id': 't',
        'type': 'title',
        'title': [
          {
            'type': 'text',
            'plain_text': title,
            'text': {'content': title},
          },
        ],
      },
      '悠gn评分': {'id': 's', 'type': 'number', 'number': yougnScore},
      'Bangumi评分': {'id': 'bs', 'type': 'number', 'number': bangumiScore},
      '封面': {'id': 'c', 'type': 'url', 'url': ''},
      '标签': {
        'id': 'tg',
        'type': 'multi_select',
        'multi_select': [
          {'name': '科幻'},
          {'name': '校园'},
        ],
      },
      '类型': {'id': 'ty', 'type': 'select', 'select': {'name': 'TV'}},
      '放送日期': {
        'id': 'ad',
        'type': 'date',
        'date': {'start': '2026-03-09'},
      },
      '短评': {
        'id': 'sr',
        'type': 'rich_text',
        'rich_text': [
          {
            'type': 'text',
            'plain_text': '这一季的节奏比上一季稳。',
            'text': {'content': '这一季的节奏比上一季稳。'},
          },
        ],
      },
      '长评': {
        'id': 'lr',
        'type': 'rich_text',
        'rich_text': [
          {
            'type': 'text',
            'plain_text': '画面稳定，节奏舒服，适合一次看完。',
            'text': {'content': '画面稳定，节奏舒服，适合一次看完。'},
          },
        ],
      },
      'Bangumi ID': {
        'id': 'bi',
        'type': 'number',
        'number': bangumiId,
      },
      '条目 ID': {
        'id': 'si',
        'type': 'rich_text',
        'rich_text': [
          {
            'type': 'text',
            'plain_text': bangumiId?.toString() ?? '',
            'text': {'content': bangumiId?.toString() ?? ''},
          },
        ],
      },
      '已追集数': {
        'id': 'we',
        'type': 'number',
        'number': watchedEpisodes,
      },
      '总集数': {
        'id': 'te',
        'type': 'number',
        'number': totalEpisodes,
      },
      '最后观看时间': {
        'id': 'lw',
        'type': 'date',
        'date': lastWatchedAt == null ? null : {'start': lastWatchedAt},
      },
      '关注日期': {
        'id': 'fd',
        'type': 'date',
        'date': {'start': '2026-01-05'},
      },
      '状态': {'id': 'st', 'type': 'select', 'select': {'name': '在看'}},
    },
  };
}

List<Map<String, dynamic>> _notionPages() {
  return [
    _notionPage(
      id: _notionPageId,
      title: '示例追番作品',
      yougnScore: 8.7,
      bangumiScore: 7.9,
      bangumiId: 101,
      watchedEpisodes: 3,
      totalEpisodes: 24,
      lastWatchedAt: '2026-03-12T21:48:00.000Z',
    ),
    _notionPage(
      id: '11111111111111111111111111111111',
      title: '候选推荐 A',
      yougnScore: 9.1,
      bangumiScore: 8.2,
    ),
    _notionPage(
      id: '22222222222222222222222222222222',
      title: '候选推荐 B',
      yougnScore: 7.4,
      bangumiScore: 6.8,
    ),
  ];
}

List<Map<String, dynamic>> _calendarDay(int weekday, String cn, String en) {
  return [
    {
      'weekday': {'id': weekday, 'en': en, 'cn': cn, 'ja': ''},
      'items': [
        {
          'id': 101,
          'type': 2,
          'name': 'Sample Title',
          'name_cn': '示例追番作品',
          'summary': '用于页面级出图的简介文本。',
          'air_date': '2026-03-09',
          'air_weekday': weekday,
          'eps': 1,
          'eps_count': 24,
        },
        {
          'id': 202,
          'type': 2,
          'name': 'Other Title',
          'name_cn': '另一部作品',
          'summary': '另一条放送条目。',
          'air_date': '2026-03-09',
          'air_weekday': weekday,
          'eps': 1,
          'eps_count': 12,
        },
      ],
    },
  ];
}

List<Map<String, dynamic>> _calendarJson() {
  const days = {
    1: ['周一', 'Mon'],
    2: ['周二', 'Tue'],
    3: ['周三', 'Wed'],
    4: ['周四', 'Thu'],
    5: ['周五', 'Fri'],
    6: ['周六', 'Sat'],
    7: ['周日', 'Sun'],
  };
  final result = <Map<String, dynamic>>[];
  days.forEach((weekday, labels) {
    result.addAll(_calendarDay(weekday, labels[0], labels[1]));
  });
  return result;
}

Map<String, dynamic> _subjectJson(int id) {
  return {
    'id': id,
    'name': 'Sample Title $id',
    'name_cn': id == 101 ? '示例追番作品' : '另一部作品',
    'summary': '用于页面级出图的简介文本。',
    'date': '2026-03-09',
    'eps': 24,
    'rating': {'score': 8.4, 'rank': 120, 'total': 1000, 'count': 500},
    'infobox': [],
    'tags': [],
  };
}

List<Map<String, dynamic>> _episodesJson() {
  return [
    {'id': 1, 'type': 0, 'sort': 1, 'ep': 1, 'airdate': '2026-03-09'},
    {'id': 2, 'type': 0, 'sort': 2, 'ep': 2, 'airdate': '2026-03-16'},
    {'id': 3, 'type': 0, 'sort': 3, 'ep': 3, 'airdate': '2026-03-23'},
  ];
}

/// http.Response 默认按 latin1 编码，中文 JSON 会直接抛"Contains invalid characters"，
/// 所以每条 mock 响应都要显式声明 charset=utf-8。
http.Response _jsonResponse(Object data) {
  return http.Response(
    jsonEncode(data),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

http.Client _fakeClient() {
  return MockClient((request) async {
    final path = request.url.path;
    final host = request.url.host;

    if (host.contains('bgm.tv')) {
      if (path == '/calendar') {
        return _jsonResponse(_calendarJson());
      }
      if (path.contains('/staffs/persons')) {
        return _jsonResponse({'data': [], 'total': 0});
      }
      if (path.startsWith('/v0/subjects/')) {
        final id = int.tryParse(path.split('/').last) ?? 0;
        return _jsonResponse(_subjectJson(id));
      }
      if (path == '/v0/episodes') {
        return _jsonResponse({'data': _episodesJson(), 'total': 3});
      }
      return _jsonResponse({});
    }

    if (host.contains('notion.com')) {
      if (request.method == 'GET' && path.startsWith('/v1/databases/')) {
        return _jsonResponse({'properties': _notionSchema()});
      }
      if (request.method == 'POST' && path.endsWith('/query')) {
        return _jsonResponse({'results': _notionPages(), 'has_more': false});
      }
      if (request.method == 'GET' && path.contains('/children')) {
        return _jsonResponse({'results': [], 'has_more': false});
      }
      return _jsonResponse({});
    }

    return _jsonResponse({});
  });
}

Future<void> _saveMapping() async {
  final storage = SettingsStorage();
  await storage.saveMappingConfig(
    MappingConfig(
      commonBindings: {
        MappingSlotKey.title: const FieldBinding(propertyName: '标题'),
        MappingSlotKey.cover: const FieldBinding(propertyName: '封面'),
        MappingSlotKey.tags: const FieldBinding(propertyName: '标签'),
        MappingSlotKey.type: const FieldBinding(propertyName: '类型'),
        MappingSlotKey.airDate: const FieldBinding(propertyName: '放送日期'),
        MappingSlotKey.followDate: const FieldBinding(propertyName: '关注日期'),
        MappingSlotKey.shortReview: const FieldBinding(propertyName: '短评'),
        MappingSlotKey.longReview: const FieldBinding(propertyName: '长评'),
        MappingSlotKey.yougnScore: const FieldBinding(propertyName: '悠gn评分'),
        MappingSlotKey.bangumiScore: const FieldBinding(propertyName: 'Bangumi评分'),
        MappingSlotKey.bangumiId: const FieldBinding(propertyName: 'Bangumi ID'),
        MappingSlotKey.subjectId: const FieldBinding(propertyName: '条目 ID'),
        MappingSlotKey.watchedEpisodes:
            const FieldBinding(propertyName: '已追集数'),
        MappingSlotKey.totalEpisodes: const FieldBinding(propertyName: '总集数'),
        MappingSlotKey.lastWatchedAt:
            const FieldBinding(propertyName: '最后观看时间'),
        MappingSlotKey.watchingStatus: const FieldBinding(propertyName: '状态'),
      },
    ),
  );
}

// 出图姿势跟 flutter_test 自己的 golden 匹配器一致：
// 1) captureImage 先在测试区里把 Future 建起来；
// 2) 再进 runAsync 里 await 它并编码成 PNG；
// 3) 用完必须 dispose，否则测试收尾会一直等栅格化，整条用例会挂到超时。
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

void main() {
  // SharedPreferences 的 mock 依赖测试绑定，先初始化再跑用例。
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadFonts('Roboto', [
      '/home/user/.local/share/fonts/truetype/noto/NotoSansSC-Regular.ttf',
      '/home/user/.local/share/fonts/truetype/dejavu/DejaVuSans.ttf',
    ]);
    await loadFonts('MaterialIcons', [
      '/home/user/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await _saveMapping();
  });

  testWidgets('放送页整页出图（网络已挡）', (tester) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    // 不调用 AppSettings.load()：它会走 flutter_secure_storage，
    // 测试环境没有该插件的实现，await 会永远挂着。需要的字段都由 _FakeSettings 直接给。
    final settings = _FakeSettings();
    final services = AppServices(client: _fakeClient());
    addTearDown(services.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppSettings>.value(value: settings),
          Provider<AppServices>.value(value: services),
        ],
        child: MaterialApp(
          theme: _theme(),
          debugShowCheckedModeBanner: false,
          home: const CalendarPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('放送'), findsWidgets);
    await _writeShot(tester, 'test/tool/out/page_calendar_page.png');
  }, timeout: const Timeout(Duration(minutes: 3)));


  testWidgets('放送页窄屏整页出图（单栏回退）', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final settings = _FakeSettings();
    final services = AppServices(client: _fakeClient());
    addTearDown(services.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppSettings>.value(value: settings),
          Provider<AppServices>.value(value: services),
        ],
        child: MaterialApp(
          theme: _theme(),
          debugShowCheckedModeBanner: false,
          home: const CalendarPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('放送'), findsWidgets);
    await _writeShot(tester, 'test/tool/out/page_calendar_narrow.png');
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('放送页画廊模式整页出图', (tester) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final settings = _GallerySettings();
    final services = AppServices(client: _fakeClient());
    addTearDown(services.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppSettings>.value(value: settings),
          Provider<AppServices>.value(value: services),
        ],
        child: MaterialApp(
          theme: _theme(),
          debugShowCheckedModeBanner: false,
          home: const CalendarPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('放送'), findsWidgets);
    await _writeShot(tester, 'test/tool/out/page_calendar_gallery.png');
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('今日安利页整页出图（网络已挡）', (tester) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final settings = _FakeSettings();
    final services = AppServices(client: _fakeClient());
    addTearDown(services.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppSettings>.value(value: settings),
          Provider<AppServices>.value(value: services),
        ],
        child: MaterialApp(
          theme: _theme(),
          debugShowCheckedModeBanner: false,
          home: const RecommendationPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('今日安利'), findsWidgets);
    await _writeShot(tester, 'test/tool/out/page_recommendation_page.png');
  }, timeout: const Timeout(Duration(minutes: 3)));

  // ===== 设置页子页（阶段五起纳入整页出图覆盖）=====

  // 映射页要真加载：走 NotionApi + 假客户端拿 schema，跟映射页布局测试同一姿势。
  Future<MappingViewModel> loadMappingViewModel(AppServices services) async {
    final model = MappingViewModel(
      notionApi: services.notionApi,
      settingsStorage: SettingsStorage(),
    );
    await model.load(_FakeSettings(), forceRefresh: true);
    return model;
  }

  testWidgets('映射页整页出图（桌面表格，网络已挡）', (tester) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final services = AppServices(client: _fakeClient());
    addTearDown(services.dispose);
    final model = await loadMappingViewModel(services);
    addTearDown(model.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: MappingView(
            model: model,
            onApplyMagicMap: () {},
            onBack: () {},
            onReset: () {},
            onSave: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Bangumi 属性'), findsOneWidget);
    await _writeShot(tester, 'test/tool/out/page_settings_mapping.png');
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('映射页窄屏整页出图（移动卡片）', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final services = AppServices(client: _fakeClient());
    addTearDown(services.dispose);
    final model = await loadMappingViewModel(services);
    addTearDown(model.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: MappingView(
            model: model,
            onApplyMagicMap: () {},
            onBack: () {},
            onReset: () {},
            onSave: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(MappingCardMobile), findsWidgets);
    await _writeShot(tester, 'test/tool/out/page_settings_mapping_narrow.png');
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('批量绑定页整页出图（双栏，状态纯本地）', (tester) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final item = _batchUiItem();
    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: BatchImportView(
            state: BatchImportViewState(
              isLoading: false,
              errorMessage: null,
              searchController: TextEditingController(),
              manualInputController: TextEditingController(),
              onlyUnbound: true,
              sortMode: BatchSortMode.similarity,
              visibleItems: [item],
              activeItem: item,
              pendingCount: 1,
              completedCount: 0,
              selectedCount: 0,
              isBulkBinding: false,
              isManualVerifying: false,
              manualVerifiedId: null,
              manualVerifiedDetail: null,
            ),
            callbacks: BatchImportViewCallbacks(
              onSearchChanged: (_) {},
              onOnlyUnboundChanged: (_) {},
              onSortChanged: (_) {},
              onOneClickBind: () {},
              onSelectItem: (_) {},
              onToggleItemSelected: (_) {},
              onSkipSelected: () {},
              onBindSelected: () {},
              onBindSingle: (_, __) {},
              onSelectCandidate: (_, __) {},
              onOpenNotionDetail: (_) {},
              onOpenBangumiDetail: (_) {},
              onOpenBangumiExternal: (_) {},
              onManualInputChanged: (_) {},
              onVerifyManual: () {},
              onBindManual: () {},
              onToggleConflict: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(BatchImportLeftPane), findsOneWidget);
    expect(find.byType(BatchImportRightPane), findsOneWidget);
    await _writeShot(tester, 'test/tool/out/page_settings_batch_import.png');
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('外观设置页整页出图', (tester) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: AppearanceSettingsView(
            state: const AppearanceSettingsViewState(
              themeModeLabel: '跟随系统',
              colorSchemeLabel: 'Kazumi',
              useDynamicColor: false,
              useSystemFont: true,
              showRatings: true,
              oledOptimization: false,
              useSystemTitleBar: false,
            ),
            callbacks: AppearanceSettingsViewCallbacks(
              onPickThemeMode: () {},
              onPickColorScheme: () {},
              onUseDynamicColorChanged: (_) {},
              onUseSystemFontChanged: (_) {},
              onShowRatingsChanged: (_) {},
              onOledOptimizationChanged: (_) {},
              onUseSystemTitleBarChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('外观'), findsOneWidget);
    await _writeShot(tester, 'test/tool/out/page_settings_appearance.png');
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('错误日志页整页出图', (tester) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: ErrorLogView(
            state: ErrorLogViewState(
              entries: [
                LogEntry(
                  level: LogLevel.error,
                  message: 'Notion 同步失败：Unauthorized (401)',
                ),
                LogEntry(
                  level: LogLevel.debug,
                  message: 'Bangumi 日历接口重试成功（第 2 次）',
                ),
                LogEntry(level: LogLevel.info, message: '放送数据已刷新'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('条记录'), findsOneWidget);
    await _writeShot(tester, 'test/tool/out/page_settings_error_log.png');
  }, timeout: const Timeout(Duration(minutes: 3)));
}

/// 批量绑定页出图用的单条本地状态（跟批量绑定布局测试同一份数据形状）。
BatchUiItem _batchUiItem() {
  const candidate = BatchImportCandidate(
    notionItem: NotionSearchItem(
      id: 'page-1',
      title: '示例追番作品',
      url: 'https://www.notion.so/page-1',
      notionId: 'a1b2c3',
      notionType: 'anime',
    ),
    matches: [
      BangumiSearchItem(
        id: 101,
        name: 'Sample Title',
        nameCn: '示例追番作品',
        summary: '',
        imageUrl: '',
        airDate: '2026-03-09',
        score: 7.9,
        rank: 0,
      ),
    ],
  );
  return buildBatchUiItem(candidate);
}
/// 画廊模式：把放送页的视图模式直接改成 gallery。
class _GallerySettings extends _FakeSettings {
  @override
  String get calendarViewMode => 'gallery';
}
