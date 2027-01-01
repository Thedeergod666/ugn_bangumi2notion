import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_utools/features/settings/presentation/sub_pages/database_settings_view.dart';

void main() {
  testWidgets('数据库设置页摆出四个输入框与两个行动按钮', (tester) async {
    final token = TextEditingController(text: 'ntn_xxx');
    final databaseId = TextEditingController(text: 'db-1');
    final movieId = TextEditingController(text: 'db-2');
    final gameId = TextEditingController(text: 'db-3');
    addTearDown(token.dispose);
    addTearDown(databaseId.dispose);
    addTearDown(movieId.dispose);
    addTearDown(gameId.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DatabaseSettingsView(
            state: const DatabaseSettingsViewState(
              isSaving: false,
              errorMessage: null,
              successMessage: null,
            ),
            callbacks: DatabaseSettingsViewCallbacks(
              onOpenNotionIntegrations: () {},
              onSaveAll: () {},
              onTestConnection: () {},
              onTokenChanged: (_) {},
              onDatabaseIdChanged: (_) {},
              onMovieDatabaseIdChanged: (_) {},
              onGameDatabaseIdChanged: (_) {},
            ),
            notionTokenController: token,
            notionDatabaseIdController: databaseId,
            notionMovieDatabaseIdController: movieId,
            notionGameDatabaseIdController: gameId,
          ),
        ),
      ),
    );

    expect(find.text('Notion 数据源'), findsOneWidget);
    expect(find.text('Notion Token'), findsOneWidget);
    expect(find.text('保存设置'), findsOneWidget);
    expect(find.text('测试连接'), findsOneWidget);
  });

  testWidgets('数据库设置页把失败与成功都说出来', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DatabaseSettingsView(
            state: const DatabaseSettingsViewState(
              isSaving: false,
              errorMessage: '连接失败',
              successMessage: '已保存',
            ),
            callbacks: DatabaseSettingsViewCallbacks(
              onOpenNotionIntegrations: () {},
              onSaveAll: () {},
              onTestConnection: () {},
              onTokenChanged: (_) {},
              onDatabaseIdChanged: (_) {},
              onMovieDatabaseIdChanged: (_) {},
              onGameDatabaseIdChanged: (_) {},
            ),
            notionTokenController: TextEditingController(),
            notionDatabaseIdController: TextEditingController(),
            notionMovieDatabaseIdController: TextEditingController(),
            notionGameDatabaseIdController: TextEditingController(),
          ),
        ),
      ),
    );

    expect(find.text('连接失败'), findsOneWidget);
    expect(find.text('已保存'), findsOneWidget);
  });
}
