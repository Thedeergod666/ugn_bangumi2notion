import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_utools/app/app_settings.dart';
import 'package:flutter_utools/core/database/settings_storage.dart';
import 'package:flutter_utools/core/network/bangumi_api.dart';
import 'package:flutter_utools/core/network/notion_api.dart';
import 'package:flutter_utools/features/airing_calendar/providers/calendar_view_model.dart';
import 'package:flutter_utools/models/mapping_config.dart';
import 'package:flutter_utools/models/mapping_schema.dart';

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

  group('CalendarViewModel 双写追番进度', () {
    late List<Map<String, dynamic>> notionWrites;
    late List<Map<String, dynamic>> bangumiWrites;
    late bool bangumiShouldFail;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      notionWrites = [];
      bangumiWrites = [];
      bangumiShouldFail = true;
    });

    Future<CalendarViewModel> buildViewModel() async {
      final storage = SettingsStorage();
      await storage.saveMappingConfig(
        MappingConfig(
          commonBindings: {
            MappingSlotKey.bangumiId:
                const FieldBinding(propertyName: 'Bangumi ID'),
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
                'Bangumi ID': {'id': 'p1', 'type': 'number', 'number': {}},
              },
            }),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/query')) {
          return http.Response(
            jsonEncode({
              'results': [
                {'id': _notionId, 'properties': {}},
              ],
            }),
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

      final viewModel = CalendarViewModel(
        bangumiApi: BangumiApi(client: client),
        notionApi: NotionApi(client: client),
        settingsStorage: storage,
      );
      await viewModel.load(_Settings());
      return viewModel;
    }

    test('Bangumi 侧失败时结果带原因，Notion 已写入', () async {
      final viewModel = await buildViewModel();

      final result = await viewModel.incrementWatchedEpisodes(101);

      expect(result, isNotNull);
      expect(result!.newWatched, 1);
      // Bangumi 失败必须被记下来，不能悄悄吞掉。
      expect(result.bangumiSyncError, isNotNull);
      // Notion 已经写入成功。
      expect(notionWrites, hasLength(1));
      expect(
        notionWrites.first['properties'],
        containsPair('已追集数', {'number': 1}),
      );
      // 失败时 Bangumi 那次请求发出去了但没成功（API 内部会重试，所以按次数统计不靠谱，
      // 只看写出去的值对不对）。
      expect(bangumiWrites, isNotEmpty);
      expect(
        bangumiWrites.every((write) => write['ep_status'] == 1),
        isTrue,
      );
    });

    test('重试只补 Bangumi 一侧，不会让进度多加一次', () async {
      final viewModel = await buildViewModel();
      final result = await viewModel.incrementWatchedEpisodes(101);
      expect(result, isNotNull);

      // Bangumi 还在失败：重试返回 false，进度不变。
      expect(await viewModel.retryBangumiSync(result!), isFalse);
      expect(bangumiWrites.length, greaterThan(1));
      expect(notionWrites, hasLength(1));

      // Bangumi 恢复：重试成功，且写的是同一个进度值。
      bangumiShouldFail = false;
      expect(await viewModel.retryBangumiSync(result!), isTrue);
      expect(bangumiWrites.last['ep_status'], 1);
      // 重试不碰 Notion，进度不会变成 2。
      expect(notionWrites, hasLength(1));
      // 任何一次写出去的进度都只能是 1：重试不会把进度多加一次。
      expect(
        bangumiWrites.every((write) => write['ep_status'] == 1),
        isTrue,
      );
    });
  });
}
