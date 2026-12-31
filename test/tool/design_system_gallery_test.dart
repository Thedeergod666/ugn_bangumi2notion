import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_utools/core/theme/kazumi_theme.dart';
import 'package:flutter_utools/core/widgets/app_state_view.dart';
import 'package:flutter_utools/core/widgets/episode_badge.dart';
import 'package:flutter_utools/core/widgets/progress_segments_bar.dart';
import 'package:flutter_utools/core/widgets/stale_cache_banner.dart';

/// 加载真实字体（必须在 tester.runAsync 里，否则会挂住）。
Future<void> loadFonts(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    final bytes = await File(p).readAsBytes();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

ThemeData _theme(Brightness brightness) {
  final seed = KazumiTheme.seeds.first;
  final scheme = KazumiTheme.buildScheme(
    brightness: brightness,
    seedColor: seed.color,
  );
  final base = brightness == Brightness.light
      ? KazumiTheme.light(scheme: scheme, useSystemFont: true)
      : KazumiTheme.dark(scheme: scheme, useSystemFont: true);
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
  );
}

Widget _gallery(ThemeData theme) {
  return MaterialApp(
    theme: theme,
    home: Scaffold(
      body: SizedBox(
        width: 900,
        height: 1000,
        child: Column(
          children: [
            StaleCacheBanner(
              cacheDate: '2026-12-30',
              onRefresh: () {},
            ),
            const Divider(height: 1),
            SizedBox(
              height: 300,
              child: AppStateView.skeleton(itemCount: 2),
            ),
            const Divider(height: 1),
            SizedBox(
              height: 215,
              child: AppStateView.message(
                icon: Icons.search_off,
                title: '没有找到匹配的条目，换个关键词试试',
              ),
            ),
            const Divider(height: 1),
            SizedBox(
              height: 215,
              child: AppStateView.message(
                icon: Icons.error_outline,
                title: '加载放送数据失败',
                actionLabel: '重试',
                onAction: () {},
                secondaryLabel: '查看详情',
                onSecondaryAction: () {},
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      EpisodeBadge(count: 12),
                      SizedBox(width: 12),
                      Text('已追 12 集'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const ProgressSegmentsBar(watched: 8, updated: 2, total: 12),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.refresh),
                        label: const Text('重试'),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton(
                        onPressed: () {},
                        child: const Text('查看详情'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('design system gallery light', (tester) async {
    await tester.runAsync(() => loadFonts('Roboto', [
      '/home/user/.local/share/fonts/truetype/noto/NotoSansSC-Regular.ttf',
      '/home/user/.local/share/fonts/truetype/dejavu/DejaVuSans.ttf',
    ]));
    await tester.runAsync(() => loadFonts('MaterialIcons', [
      '/home/user/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]));
    tester.view.physicalSize = const Size(1800, 2000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_gallery(_theme(Brightness.light)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('design_system_light.png'),
    );
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('design system gallery dark', (tester) async {
    await tester.runAsync(() => loadFonts('Roboto', [
      '/home/user/.local/share/fonts/truetype/noto/NotoSansSC-Regular.ttf',
      '/home/user/.local/share/fonts/truetype/dejavu/DejaVuSans.ttf',
    ]));
    await tester.runAsync(() => loadFonts('MaterialIcons', [
      '/home/user/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]));
    tester.view.physicalSize = const Size(1800, 2000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_gallery(_theme(Brightness.dark)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('design_system_dark.png'),
    );
  }, timeout: const Timeout(Duration(minutes: 2)));
}
