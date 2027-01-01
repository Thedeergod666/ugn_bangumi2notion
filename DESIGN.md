# 悠gn追番助手 · 设计基线（DESIGN.md）

> 本文是 oil-ui 的输入底稿，也是 oil-frontend 落地样式与组件时的准绳。
> 要改视觉，先改这里，再改代码；代码与本文冲突时，以本文为准并同步修代码。

## 设计北极星

**桌面端为主的追番控制台**：一屏之内看清「今天该追什么、追到哪、要不要 +1」，所有高频动作用一次点击完成。

风格取向：Material 3 打底 + 自有主题层。Material 负责控件行为与无障碍，Kazumi 主题负责配色、圆角、面板与卡片质感。整体安静、信息密、克制——不做装饰性大图，不做炫技动画。

## 1. 色彩

| 用途 | 取值来源 |
| --- | --- |
| 主题种子（用户可换 9 套，外观设置页） | `KazumiTheme.seeds`：默认 #5ABF9B、青 #4DB6AC、蓝 #4A90E2、靛 #5C6BC0、紫 #8E7CCF、粉 #E573B9、黄 #F6C453、橙 #F39C5E、深橙 #E66A2E |
| 页面背景（渐变） | `MappingThemeExtension.pageBgTop / pageBgBottom` |
| 面板与卡片 | `MappingThemeExtension.panelColor`、`ContentModuleThemeExtension.containerColor` |
| 状态语义色 | `MappingThemeExtension.configuredColor` #00B879、`warningColor` #E2A700、`errorColor` #E05353 |
| 追番徽标 | `ContentModuleThemeExtension.badgeColor` / `badgeTextColor` |
| 进度三段 | `ContentModuleThemeExtension.progressWatchedColor / progressUpdatedColor / progressRemainingColor` |
| 深色中性色阶（OLED） | `KazumiTheme` 的 OLED 分支，仅改中性色，不动语义色 |

规则：

- 页面与组件里**不再写死颜色**，一律取 `ColorScheme` 或对应 `ThemeExtension`；写死值只允许出现在 `lib/core/theme/` 内。
- 状态语义色只表达「已配置 / 警告 / 错误」三件事，不当装饰色使用。
- 例外：压在图片上的遮罩与反色文字（如封面图上的黑色渐变遮罩与白字）属于固定对比度处理，
  可以写死；除此之外状态色一律走 `MappingThemeExtension` / `ColorScheme`。
- 深浅色都由同一 seed 派生；OLED 模式只调中性色阶，保证两种模式下的对比度一致。

## 2. 字体与排版

- 正文：Noto Sans SC（google_fonts，运行时联网；离线回退系统字体，设置页可切系统字体）。
- 层级：
  - `titleLarge` — 页面标题（AppBar）
  - `titleMedium` — 区块标题、状态页标题
  - `bodyMedium` — 正文与说明
  - `labelSmall` / `labelMedium` — 徽标、计数、次要说明
- 关键数字（评分、进度、计数）用 w600/w700，不用斜体、不用彩色强调。

## 3. 间距与圆角（Token）

| Token | 值 | 用在哪 |
| --- | --- | --- |
| `AppSpacing.xs / sm / md / lg` | 4 / 8 / 12 / 16 | 图标与文字 8-12；页面内边距 16 |
| `AppSpacing.card` | 20 | 卡片内 20-24 |
| `AppSpacing.xl / xxl` | 24 / 32 | 区块间距 20-32；弹层 24 |
| `AppRadius.tiny / chip` | 6 / 8 | 小徽标 6；胶囊标签、图标底板 8 |
| `AppRadius.row / tag / panel` | 10 / 12 / 14 | 列表行 10；标签 12；面板 14 |
| `AppRadius.block / large / card` | 16 / 18 / 20 | 区块包裹 16；主题大圆角 18；卡片 20 |
| `AppRadius.sheet / pill` | 24 / 999 | 底部弹层、内容区宽屏包裹 24；胶囊 999 |

主题圆角与 Token 同源：`KazumiTheme` 的大圆角取 `AppRadius.large`、`MappingThemeExtension.panelRadius` 取 `AppRadius.panel`、`rowRadius` 取 `AppRadius.row`，不要各写各的。

**取值规则**

- 结构性的间距（页面内边距、卡片内边距、区块间距、行间距）一律从 `AppSpacing` 取，且必须落在 4 / 8 / 12 / 16 / 20 / 24 / 32 这条阶梯上；阶梯外的旧值（如 14、10）按语义就近归位（页面与卡片内边距归 16，组件内的小间隙归 8）。
- 圆角一律从 `AppRadius` 取，阶梯为 6 / 8 / 10 / 12 / 14 / 16 / 18 / 20 / 24 / 999。
- 例外：组件内部的像素级微调（1px 描边、1-2px 缝隙、图标与文字的贴合偏移）保留裸值，因为它们对齐的是像素网格而不是间距阶梯。

## 4. 断点与布局

以代码为准（`lib/core/layout/breakpoints.dart`）：

| 宽度 | 布局 |
| --- | --- |
| < 600（narrow） | 底部 `NavigationBar`；内容区无圆角无阴影；桌面系统标题栏时隐藏 AppBar |
| 600-840（medium） | `NavigationRail` 收起态（88px） |
| ≥ 840（wide） | `NavigationRail` 展开态（240px）+ 底部浅色/深色切换 |

内容区宽屏带 24 圆角 + 阴影包裹，窄屏直接铺满。

> 旧文档 `docs/product_refactor.md` 写的 720/1100 断点与代码不符，以本文为准。

### 4.1 放送页版式（工作台）

放送页只回答一件事：**今天该追什么、追到哪、要不要 +1**。这三件事必须在一屏之内看得见。

宽屏（≥ 840）两栏：

| 位置 | 内容 |
| --- | --- |
| 顶部概览条 | 今天要追几部 / 已在追 / 还没追完 / 已追集数 / 最近观看时间；右侧是列表-画廊切换 |
| 次行 | 周一至周日 chips（今天高亮、带条目数），点一下换到那天 |
| 左栏（flex 7） | 「今天要追的」紧凑行：封面 48×64 + 标题 + 悠gn/BGM 评分 + 进度条 + 已追/共 + 已绑定 + 行内 +1 |
| 右栏（flex 5） | 「追番总览」竖排汇总卡：封面 + 评分 + 进度 + 周一更新 / 最近更新 / 下次更新 / 最近观看 + 已追/已更/共 + +1 + 未读徽标 |

窄屏（< 840）退回单栏，顺序是：概览条（横向滚动，不溢出）→ 周 chips → 今天要追的 → 追番总览。

画廊模式保持整幅网格，切换开关挪到概览条右侧。

规则：

- 概览条的数字来自当天条目与已追集合的实时统计，不写死；空态显示「今天没有放送条目」，不留白。
- 绑定面板无论当天有没有条目都渲染，否则空态当天右栏会整块消失。
- +1 是按钮，长按行是复制标题，两者不互相吞掉。
- 原来那条横向绑定卡轨道改成右栏竖排汇总，信息一条不少，只是换位置。


## 5. 状态与空态（统一走 AppStateView）

- `AppStateView.loading()`：转圈，可选一句说明。
- `AppStateView.skeleton(itemCount: n)`：骨架占位，加载时先占住版面（放送页与今日安利页用这个，内容出现时不整页跳动）。
- `AppStateView.message()`：图标（48）+ 标题 + 主行动（`FilledButton.icon`）+ 可选次行动（`OutlinedButton`）。

规则：

- 每个页面的加载 / 空 / 错 / 未配置都走 `AppStateView`，页面里不各写一套居中提示。
- 主行动默认是"刷新/重试"；配置缺失时主行动改成"去设置/去映射"，并指向对应路由。
- 错误态可带次行动"查看详情"，复用 `ErrorDetailDialog` 展示错误与堆栈。
- 文案说清「发生了什么 + 下一步能做什么」，不写"出错了"这类没信息量的句子。

## 6. 共享组件清单（`lib/core/widgets/`）

`navigation_shell`（壳与导航）、`app_state_view`（加载/空/错）、`episode_badge`（追番徽标）、`progress_segments_bar`（进度三段）、`view_mode_toggle`（列表/画廊切换）、`undo_snack_bar`（带撤销的提示）、`error_detail_dialog`（错误详情）、`sidebar_recommendation_card`（侧栏推荐卡，暂未启用）。

新增的可复用视图放这里；只在单个页面用、且行为稳定的才留在页面内。

## 7. 动效

| Token | 时长 | 用在哪 |
| --- | --- | --- |
| `AppMotion.fast` | 120ms | 按下、悬停等即时反馈 |
| `AppMotion.normal` | 200ms | 状态切换、列表项出现 |
| `AppMotion.slow` | 320ms | 大面积出场、卡片展开 |

不做装饰性连续动画；列表滚动不做自定义视差。

## 8. 验收方式（Flutter 专用）

浏览器截图在这个项目里不适用（Flutter 不是 DOM，且构建机无 Chrome）。改用：

1. `flutter analyze` 必须 0 error；
2. `flutter test` 不得新增失败（现有基线见 `docs/ux/flows.md` 末尾）；
3. 视觉改动用 widget 测试 `--update-goldens` 出 PNG 人工/看图复核，见 `test/tool/`：
   - `page_golden_test.dart`：View 层逐像素基线（放送页、今日安利页）。
   - `page_level_shot_test.dart`：整页级出图，渲染真实页面并用 MockClient 挡掉
     Bangumi / Notion 请求，产物在 `test/tool/out/`，用来做重构前后对照
     （见 `docs/ux/compare/`）。

出图时的两个坑：加载字体必须包在 `tester.runAsync()` 里；主题测试要用 `useSystemFont: true`，否则 google_fonts 会尝试联网取字体而挂住。

## 9. 文档冲突与取舍

- `docs/Kazumi UI 实现产品需求文档 (PRD).md` 是参考 Kazumi 产品的旧稿，只当灵感，不作为本项目规范。
- `docs/product_refactor.md` 的断点与部分页面描述已过时，以本文与代码为准。
- `docs/plans/` 下的历史方案保留作决策记录，不回改。
