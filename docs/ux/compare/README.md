# 重构前后对照图（整页级）

> 生成方式：`test/tool/page_level_shot_test.dart` 渲染**真实页面**（带 Provider 与网络调用），
> 网络请求由脚本内的 MockClient 挡掉（Bangumi 与 Notion 返回固定数据），所以不触网、可复现。
> before = 基线提交 362a31e（用同一份脚本在基线 worktree 上跑出来的），
> after = 当前分支 `feature/oil-restyle`。

| 页面 | before | after |
| --- | --- | --- |
| 放送页 | `before_page_calendar.png` | `after_page_calendar.png` |
| 今日安利页 | `before_page_recommendation.png` | `after_page_recommendation.png` |

## 看图能看出什么

- **观感基本没变**：配色、层级、卡片结构、徽标与进度条都一样；改动集中在间距与圆角归位。
- 放送页绑定卡片从 236px 高调到 240px：卡片内边距从 14 归到 16（阶梯值）后，
  内容会溢出 4px，所以把卡片高度补上 4px，而不是让内容溢出。
- 评分徽标（悠gn / BGM）由左右 10 / 上下 6 归到 8 / 4，胶囊更紧凑，间距统一到阶梯。
- 安利页的推荐卡、排名分布、最近观看三块整体上移，是页面级内边距归位的结果。

## 复现方式

```bash
# 当前分支
flutter test test/tool/page_level_shot_test.dart

# 基线对照
git worktree add ../before 362a31e
cp test/tool/page_level_shot_test.dart ../before/test/tool/
cd ../before && flutter test test/tool/page_level_shot_test.dart
```

产物落在各自的 `test/tool/out/`（当天快照，页面里带今天的日期，不是逐像素回归基线；
逐像素基线在 `test/tool/page_golden_test.dart`）。

## 第二轮：放送页真重排（阶段五）

第一轮对照图的结论是"观感没变"——那一轮只做了 Token 归位与状态视图落地，排布确实没动。
这一轮把放送页按工作台重排，差别在版式本身。

| 图 | 文件 | 说明 |
| --- | --- | --- |
| 重排前 | `relayout_before_page_calendar.png` | 阶段四的放送页：上下两段，绑定卡横向轨道 |
| 重排后 | `relayout_after_page_calendar.png` | 概览条 + 周 chips + 左「今天要追的」+ 右「追番总览」 |
| 重排后（窄屏 390×844） | `relayout_after_page_calendar_narrow.png` | 退回单栏，统计横滚 + 视图切换常驻 |
| 重排后（画廊模式） | `relayout_after_page_calendar_gallery.png` | 画廊仍是整幅网格 |
| 方向 0 | `direction_0_current.png` | 现状原型（对照用） |
| 方向 A | `direction_a_workbench.png` | 双栏工作台原型 → 本轮落地的就是它 |
| 方向 B | `direction_b_compact.png` | 单栏紧凑清单原型 → 备选，主人点头再换 |

> 生成方式：`test/tool/layout_directions_test.dart` 出三张方向图，
> `test/tool/page_level_shot_test.dart` 出真实页面整页图。

差别看得见的地方：

- 顶部多了一条概览条：今天要追几部、已在追、还没追完、已追集数、最近观看，外加列表/画廊切换。
- 绑定卡从"下方横向一排"挪到"右栏竖排汇总"，左栏让位给"今天要追的"紧凑行。
- 一行之内放得下封面、标题、评分、进度、已追/共、已绑定和 +1，不用再点开卡片看细节。
