import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_utools/core/utils/logging.dart';
import 'package:flutter_utools/features/settings/presentation/sub_pages/error_log_view.dart';

void main() {
  Widget wrap(ErrorLogViewState state) {
    return MaterialApp(
      home: Scaffold(body: ErrorLogView(state: state)),
    );
  }

  testWidgets('错误日志页空态说得清没有记录', (tester) async {
    await tester.pumpWidget(wrap(const ErrorLogViewState(entries: [])));

    expect(find.text('共 0 条记录'), findsOneWidget);
    expect(find.text('暂无错误日志'), findsOneWidget);
  });

  testWidgets('错误日志页列出每条记录与等级', (tester) async {
    await tester.pumpWidget(
      wrap(
        ErrorLogViewState(
          entries: [
            LogEntry(level: LogLevel.error, message: '同步失败'),
            LogEntry(level: LogLevel.info, message: '已刷新'),
          ],
        ),
      ),
    );

    expect(find.text('共 2 条记录'), findsOneWidget);
    expect(find.text('同步失败'), findsOneWidget);
    expect(find.text('已刷新'), findsOneWidget);
    expect(find.text('ERROR'), findsOneWidget);
    expect(find.text('INFO'), findsOneWidget);
  });
}
