import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_utools/core/theme/kazumi_theme.dart';
import 'package:flutter_utools/core/widgets/episode_badge.dart';

/// 加载真实字体（必须放在 tester.runAsync 里，否则 FontLoader 在 widget test 的
/// fake async 区域里拿不到引擎回调，会一直挂着）。
Future<void> loadFonts(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    final bytes = await File(p).readAsBytes();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

void main() {
  testWidgets('UI render probe: theme + shared widgets -> PNG', (tester) async {
    await tester.runAsync(() => loadFonts('Roboto', [
      '/home/user/.local/share/fonts/truetype/noto/NotoSansSC-Regular.ttf',
      '/home/user/.local/share/fonts/truetype/dejavu/DejaVuSans.ttf',
    ]));
    await tester.runAsync(() => loadFonts('MaterialIcons', [
      '/home/user/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]));

    tester.view.physicalSize = const Size(900, 560);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final seed = KazumiTheme.seeds.first;
    final scheme = KazumiTheme.buildScheme(
      brightness: Brightness.light,
      seedColor: seed.color,
    );
    final base = KazumiTheme.light(scheme: scheme, useSystemFont: true);
    final theme = base.copyWith(
      textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Center(
            child: Card(
              margin: const EdgeInsets.all(24),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('悠gn追番助手', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text('放送页 / 今日安利 / 搜索 / 设置', style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 16),
                    const Row(
                      children: [
                        EpisodeBadge(count: 12),
                        SizedBox(width: 12),
                        Text('EpisodeBadge', style: TextStyle(fontFamily: 'Roboto')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('ui_render_probe.png'),
    );
  }, timeout: const Timeout(Duration(minutes: 2)));
}
