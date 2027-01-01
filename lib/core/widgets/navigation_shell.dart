import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app_settings.dart';
import '../layout/breakpoints.dart';
import '../theme/app_tokens.dart';
import '../theme/mapping_theme_extension.dart';
// import 'sidebar_recommendation_card.dart';

class NavigationShell extends StatelessWidget {
  const NavigationShell({
    super.key,
    required this.title,
    required this.selectedRoute,
    required this.child,
    this.actions,
    this.onBack,
  });

  final String title;
  final String selectedRoute;
  final Widget child;
  final List<Widget>? actions;
  final VoidCallback? onBack;

  int _selectedIndex() {
    switch (selectedRoute) {
      case '/calendar':
        return 0;
      case '/recommendation':
        return 1;
      case '/search':
        return 2;
      case '/settings':
      case '/mapping':
        return 3;
      default:
        return 0;
    }
  }

  void _handleDestinationSelected(BuildContext context, int index) {
    String route;
    switch (index) {
      case 3:
        route = '/settings';
        break;
      case 1:
        route = '/recommendation';
        break;
      case 2:
        route = '/search';
        break;
      case 0:
      default:
        route = '/calendar';
        break;
    }
    if (route == selectedRoute) {
      return;
    }
    Navigator.pushReplacementNamed(context, route);
  }

  Future<void> _toggleTheme(BuildContext context) async {
    final settings = context.read<AppSettings>();
    final currentMode = settings.themeMode;
    ThemeMode newMode;
    if (currentMode == ThemeMode.light) {
      newMode = ThemeMode.dark;
    } else if (currentMode == ThemeMode.dark) {
      newMode = ThemeMode.light;
    } else {
      final brightness = MediaQuery.of(context).platformBrightness;
      newMode =
          brightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    }
    await settings.setThemeMode(newMode);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final mappingExt = Theme.of(context).extension<MappingThemeExtension>();
    final settings = context.watch<AppSettings>();
    final isDesktop =
        Platform.isWindows || Platform.isMacOS || Platform.isLinux;
    final showAppBar =
        onBack != null || !(isDesktop && settings.useSystemTitleBar);

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Breakpoints.sizeForWidth(constraints.maxWidth);
        final isCompact = size == ScreenSize.narrow;
        final isExpanded = size == ScreenSize.wide;
        final useRail = !isCompact;
        final useBottomNav = isCompact && onBack == null;

        final contentRadius =
            isCompact ? BorderRadius.zero : BorderRadius.circular(AppRadius.sheet);
        final surfaceBorder = isCompact
            ? null
            : Border.all(
                color:
                    mappingExt?.panelBorderColor ?? colorScheme.outlineVariant,
              );

        final content = Container(
          decoration: BoxDecoration(
            color: mappingExt?.panelColor ?? colorScheme.surface,
            borderRadius: contentRadius,
            border: surfaceBorder,
            boxShadow: isCompact
                ? null
                : [
                    BoxShadow(
                      color: colorScheme.shadow.withValues(
                        alpha: mappingExt?.elevationShadowOpacity ?? 0.08,
                      ),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                  ],
          ),
          child: ClipRRect(
            borderRadius: contentRadius,
            child: child,
          ),
        );

        return Scaffold(
          backgroundColor: mappingExt?.pageBgBottom ?? colorScheme.surface,
          appBar: showAppBar
              ? AppBar(
                  title: Text(title),
                  automaticallyImplyLeading: onBack != null,
                  leading: onBack == null
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.arrow_back),
                          onPressed: onBack,
                        ),
                  actions: actions,
                )
              : null,
          bottomNavigationBar: useBottomNav
              ? NavigationBar(
                  selectedIndex: _selectedIndex(),
                  onDestinationSelected: (index) =>
                      _handleDestinationSelected(context, index),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.calendar_month),
                      label: '放送',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.recommend),
                      label: '推荐',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.search),
                      label: '搜索',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.settings),
                      label: '设置',
                    ),
                  ],
                )
              : null,
          body: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  mappingExt?.pageBgTop ?? colorScheme.surfaceContainerLowest,
                  mappingExt?.pageBgBottom ?? colorScheme.surface,
                ],
              ),
            ),
            child: useRail
                ? Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.md,
                          AppSpacing.md,
                          AppSpacing.md,
                        ),
                        child: SizedBox(
                          width: isExpanded ? 240 : 88,
                          child: Container(
                            decoration: BoxDecoration(
                              color:
                                  mappingExt?.panelColor ?? colorScheme.surface,
                              borderRadius: BorderRadius.circular(AppRadius.sheet),
                              border: Border.all(
                                color: mappingExt?.panelBorderColor ??
                                    colorScheme.outlineVariant,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: colorScheme.shadow.withValues(
                                    alpha: mappingExt?.elevationShadowOpacity ??
                                        0.08,
                                  ),
                                  blurRadius: 26,
                                  offset: const Offset(0, 12),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(AppRadius.sheet),
                              child: Column(
                                children: [
                                  Expanded(
                                    child: NavigationRail(
                                      selectedIndex: _selectedIndex(),
                                      extended: isExpanded,
                                      groupAlignment: -1.0,
                                      useIndicator: true,
                                      indicatorShape: const StadiumBorder(),
                                      minWidth: 72,
                                      minExtendedWidth: 220,
                                      destinations: const [
                                        NavigationRailDestination(
                                          icon: Icon(Icons.calendar_month),
                                          label: Text('放送页'),
                                        ),
                                        NavigationRailDestination(
                                          icon: Icon(Icons.recommend),
                                          label: Text('推荐页'),
                                        ),
                                        NavigationRailDestination(
                                          icon: Icon(Icons.search),
                                          label: Text('搜索页'),
                                        ),
                                        NavigationRailDestination(
                                          icon: Icon(Icons.settings),
                                          label: Text('设置页'),
                                        ),
                                      ],
                                      onDestinationSelected: (index) =>
                                          _handleDestinationSelected(
                                              context, index),
                                    ),
                                  ),
                                  // 暂时隐藏侧边栏推荐模块。
                                  // Padding(
                                  //   padding: const EdgeInsets.symmetric(
                                  //       horizontal: 12),
                                  //   child: SizedBox(
                                  //     height: isExpanded ? 220 : 140,
                                  //     child: SidebarRecommendationCard(
                                  //       extended: isExpanded,
                                  //       compact: !isExpanded,
                                  //     ),
                                  //   ),
                                  // ),
                                  if (isExpanded) ...[
                                    const SizedBox(height: AppSpacing.md),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.md),
                                      child: Consumer<AppSettings>(
                                        builder: (context, settings, _) {
                                          final mode = settings.themeMode;
                                          final isDark = mode ==
                                                  ThemeMode.dark ||
                                              (mode == ThemeMode.system &&
                                                  MediaQuery.of(context)
                                                          .platformBrightness ==
                                                      Brightness.dark);
                                          final icon = isDark
                                              ? Icons.light_mode
                                              : Icons.dark_mode;
                                          final label =
                                              isDark ? '浅色模式' : '深色模式';

                                          return TextButton.icon(
                                            onPressed: () =>
                                                _toggleTheme(context),
                                            icon: Icon(icon),
                                            label: Text(label),
                                            style: TextButton.styleFrom(
                                              alignment: Alignment.centerLeft,
                                              minimumSize: const Size(
                                                  double.infinity, 48),
                                              backgroundColor: colorScheme
                                                  .surfaceContainerLow,
                                              foregroundColor:
                                                  colorScheme.onSurfaceVariant,
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.lg),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            0,
                            AppSpacing.md,
                            AppSpacing.lg,
                            AppSpacing.md,
                          ),
                          child: content,
                        ),
                      ),
                    ],
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    child: content,
                  ),
          ),
        );
      },
    );
  }
}
