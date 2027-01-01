import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_utools/app/app_settings.dart';
import 'package:flutter_utools/core/database/settings_storage.dart';
import 'package:flutter_utools/core/network/bangumi_api.dart';
import 'package:flutter_utools/core/network/notion_api.dart';
import 'package:flutter_utools/features/dashboard/providers/recommendation_view_model.dart';
import 'package:flutter_utools/models/mapping_config.dart';
import 'package:flutter_utools/models/mapping_schema.dart';
import 'package:flutter_utools/models/notion_models.dart';

const _notionId = '0123456789abcdef0123456789abcdef';

class _Settings extends AppSettings {
  @override
  String get notionToken => 'notion-token';

  @override
  String get notionDatabaseId => _notionId;

  @override
  String get bangumiAccessToken => 'bangumi-token';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RecommendationViewModel 双写追番进度', () {
    late List<Map<String, dynamic>> notionWrites;
    late List<Map<String, dynamic>> bangumiWrites;
    late bool bangumiShouldFail;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      notionWrites = [];
      bangumiWrites = [];
      bangumiShouldFail = true;
    });

    Future<RecommendationViewModel> buildViewModel() async {
      final storage = SettingsStorage();
      await storage.saveMappingConfig(
        MappingConfig(
          commonBindings: {
            MappingSlotKey.watchedEpisodes:
                const FieldBinding(propertyName: '已追集数'),
            MappingSlotKey.lastWatchedAt:
                const FieldBinding(propertyName: '最后观看时间'),
          },
        ),
      );

      final client = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'GET' && path.startsWith('/v1/databases/')) {
          return http.Response(
            jsonEncode({
              'properties': {
                '已追集数': {'id': 'p1', 'type': 'number', 'number': {}},
                'Bangumi ID': {'id': 'p2', 'type': 'number', 'number': {}},
              },
            }),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/query')) {
          return http.Response(
            jsonEncode({'results': [], 'has_more': false}),
            200,
          );
        }
        if (request.method == 'PATCH' && path.startsWith('/v1/pages/')) {
          notionWrites.add(jsonDecode(request.body) as Map<String, dynamic>);
          return http.Response('{}', 200);
        }
        if (path.contains('/v0/users/-/collections/')) {
          bangumiWrites.add(jsonDecode(request.body) as Map<String, dynamic>);
          if (bangumiShouldFail) {
            return http.Response('{"message":"boom"}', 500);
          }
          return http.Response('{}', 200);
        }
        return http.Response('{}', 200);
      });

      final viewModel = RecommendationViewModel(
        notionApi: NotionApi(client: client),
        bangumiApi: BangumiApi(client: client),
        settingsStorage: storage,
      );
      await viewModel.load(_Settings());
      return viewModel;
    }

    NotionWatchEntry buildEntry() {
      return const NotionWatchEntry(
        id: _notionId,
        title: '示例条目',
        watchedEpisodes: 3,
        totalEpisodes: 12,
        bangumiId: '101',
      );
    }

    test('Bangumi 侧失败时结果带原因，Notion 已写入', () async {
      final viewModel = await buildViewModel();

      final result = await viewModel.incrementRecentWatch(buildEntry());

      expect(result, isNotNull);
      expect(result!.newWatched, 4);
      // Bangumi 失败必须被记下来，不能悄悄吞掉。
      expect(result.bangumiSyncError, isNotNull);
      expect(result.bangumiSubjectId, 101);
      // Notion 已经写入成功。
      expect(notionWrites, hasLength(1));
      expect(
        notionWrites.first['properties'],
        containsPair('已追集数', {'number': 4}),
      );
      // API 内部会重试，所以按次数统计不靠谱，只看写出去的值对不对。
      expect(bangumiWrites, isNotEmpty);
      expect(
        bangumiWrites.every((write) => write['ep_status'] == 4),
        isTrue,
      );
    });

    test('重试只补 Bangumi 一侧，不会让进度多加一次', () async {
      final viewModel = await buildViewModel();
      final result = await viewModel.incrementRecentWatch(buildEntry());
      expect(result, isNotNull);

      // Bangumi 还在失败：重试返回 false，进度不变。
      expect(await viewModel.retryBangumiSync(result!), isFalse);
      expect(bangumiWrites.length, greaterThan(1));
      expect(notionWrites, hasLength(1));

      // Bangumi 恢复：重试成功，且写的是同一个进度值。
      bangumiShouldFail = false;
      expect(await viewModel.retryBangumiSync(result!), isTrue);
      expect(bangumiWrites.last['ep_status'], 4);
      // 重试不碰 Notion，进度不会变成 5。
      expect(notionWrites, hasLength(1));
      expect(
        bangumiWrites.every((write) => write['ep_status'] == 4),
        isTrue,
      );
    });
  });
}
