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
