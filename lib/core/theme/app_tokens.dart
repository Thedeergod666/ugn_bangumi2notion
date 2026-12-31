import 'package:flutter/material.dart';

/// 全局间距 Token。
///
/// 页面与共享组件统一从这里取值，避免同一个间距在不同页面出现多种写法。
/// 需要新一档时在这里加常量并同步 [DESIGN.md]，不要在页面里写裸数字。
class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// 圆角 Token。
///
/// 数值与主题里的圆角保持一致：[KazumiTheme] 的大圆角 18、
/// [MappingThemeExtension] 的面板圆角 14、列表行圆角 10。
class AppRadius {
  const AppRadius._();

  static const double row = 10;
  static const double panel = 14;
  static const double card = 20;
  static const double sheet = 24;
  static const double pill = 999;
}

/// 动效时长 Token。
///
/// 轻反馈用 [fast]，常规状态切换用 [normal]，大面积出场用 [slow]。
class AppMotion {
  const AppMotion._();

  static const Duration fast = Duration(milliseconds: 120);
  static const Duration normal = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 320);
}
