import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_utools/features/settings/presentation/sub_pages/appearance_settings_view.dart';

AppearanceSettingsViewState _state() {
  return const AppearanceSettingsViewState(
    themeModeLabel: '跟随系统',
    colorSchemeLabel: 'Kazumi',
    useDynamicColor: false,
    useSystemFont: true,
    showRatings: true,
    oledOptimization: false,
    useSystemTitleBar: false,
  );
}

AppearanceSettingsViewCallbacks _callbacks() {
  return AppearanceSettingsViewCallbacks(
    onPickThemeMode: () {},
    onPickColorScheme: () {},
    onUseDynamicColorChanged: (_) {},
    onUseSystemFontChanged: (_) {},
    onShowRatingsChanged: (_) {},
    onOledOptimizationChanged: (_) {},
    onUseSystemTitleBarChanged: (_) {},
  );
}

void main() {
  testWidgets('外观设置页把每个开关与说明都摆出来', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppearanceSettingsView(state: _state(), callbacks: _callbacks()),
        ),
      ),
    );

    expect(find.text('外观'), findsOneWidget);
    expect(find.text('主题模式'), findsOneWidget);
    expect(find.text('配色方案'), findsOneWidget);
    expect(find.text('动态配色'), findsOneWidget);
    expect(find.text('使用系统字体'), findsOneWidget);
    expect(find.text('显示评分'), findsOneWidget);
    // 「OLED 优化」既是分区标题也是开关标题，所以是两处。
    expect(find.text('OLED 优化'), findsNWidgets(2));
    expect(find.text('使用系统标题栏'), findsOneWidget);
    expect(find.text('关闭后使用内置字体'), findsOneWidget);
  });

  testWidgets('外观设置页点开关会把新值回传', (tester) async {
    bool? toggled;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppearanceSettingsView(
            state: _state(),
            callbacks: AppearanceSettingsViewCallbacks(
              onPickThemeMode: () {},
              onPickColorScheme: () {},
              onUseDynamicColorChanged: (_) {},
              onUseSystemFontChanged: (value) => toggled = value,
              onShowRatingsChanged: (_) {},
              onOledOptimizationChanged: (_) {},
              onUseSystemTitleBarChanged: (_) {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('使用系统字体'));
    await tester.pump();

    expect(toggled, isFalse);
  });
}
