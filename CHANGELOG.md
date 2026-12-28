# CHANGELOG.md — 未提交累计净变更

- **基准提交（HEAD）**：`ccf1b0b`（`chore: snapshot prior rounds before subject swipe, settings, and changelog updates`）
- **合并规则**：按 `AGENTS.md` 第 9 条，每轮结束依据 `ROUND_CHANGE.md` 合并更新，去除重复修改与已被后续方案覆盖的中间状态。

## 条目详情页
- 左滑提示组件 `RightSwipeHintWrap` 改用向左细线箭头 `sys.symbol.chevron_left`（`text_secondary`），宽度 `48vp` 浮动叠加于内容右边缘之上，移除章节/简介/日志/帖子/吐槽 5 处额外 `+ 18` vp 右侧留白。
- 右滑浮层接入全局沉浸光感档位：开启时使用 3 层阶梯 `backdropBlur` + 水平 `linearGradient` 渐隐（按 `ultra_thin`/`thin`/`regular` 调节强度与不透明度），关闭时退化为无模糊纯渐变遮罩 + 左箭头。
- 日志/帖子左滑半模态面板内的 `Navigation` 根列表设为 `$r('app.color.bg_canvas')`，推入的 `NavDestination` 及内层容器设为 `$r('app.color.bg_surface')` + 左侧细边框 hairline（关闭光感 `1vp` / 开启 `0.5vp`），采用 `NavigationSystemTransitionType.SLIDE_RIGHT`（减弱动效时为 `NONE`），并移除原 `.shadow`/`.clip` 解决透明叠影、切字及返回黑带问题。
- 面板内详情页使用自定义 `buildSheetDestTitle`（右侧预留 `60vp` + 单行省略），避免长标题与右上角 `×` 按钮重叠。
- 接入新增偏好：简介/日志/帖子/吐槽预览数量（`1a`）、下半部 7 个板块显示开关与排序（`1b`）、点击日志/帖子打开方式（半模态面板/独立页面，`1c`）、左滑提示浮层显示开关（`1d`）、默认半模态展开高度（`3b`）、统一时间显示格式（`2b`）。

## 设置页与主题系统
- 「外观与主题色」顺序调整为：外观深浅色模式 → 沉浸光感样式档位 → 应用主题色（8 预设）→ 自定义十六进制主题色与原生调色器 → 历史自定义色收藏；移除「常见二次元色板快捷点选」及 `ThemePalette.ets` 死代码 `AnimeSwatchItem` / `ANIME_SWATCHES`。
- 原生调色器 `HdsColorPicker` 与十六进制输入框共享 `customHexDraft` 草稿预览，新增「确认应用主题色」「重置为当前」及仅在草稿变动时显示的「待确认修改」提示；修复 `ThemePalette.normalizeHex()` 支持剥离 `#AARRGGBB` Alpha 前缀。
- 历史自定义色收藏支持「一键清空」，并修复保存空收藏数组 `[]` 被重置为默认值的问题（`2c`）。
- 「发现与频道」基本功能导航新增直观网格编辑器（仅限现有 10 项：右上角 `×` 移除至少留 1 项、选中左/右移调序、下方 `+` 添加池、恢复默认），与 `DiscoverTabView` 实时同步。
- 新增「条目详情页」设置分类面板；更新「文字、阅读与时间」标题并补充长文阅读字号（`2a`）与时间显示格式（`2b`）；「界面与交互」补充半模态默认高度（`3b`）与减弱动态效果（`3c`）；「启动默认页签」补充记忆上次退出页签（`3a`）；「网络代理与数据源」补充连接/读取超时设置（`4a`）；「图片清晰度与缓存」补充仅 Wi-Fi 后台静默刷新、缓存新鲜度策略（`4c`）及图片/接口 JSON/Cookie/搜索历史 4 项独立统计与清理（`4b`）；「JSON 备份与 WebDAV 云同步」新增「仅导出应用设置 JSON（不含进度/凭证）」（`4d`）。
- 设置半模态 `Scroll()` 增加 `.align(Alignment.Top)` 修复短内容垂直居中悬浮问题，并同步扩展设置搜索关键词索引。

## 核心逻辑、工具类与测试
- 新增 `TimeFormatHelper.ets`，统一支持相对/绝对时间展示，接入条目页、阅读面板、日志/帖子独立页、超展开及时间胶囊。
- `AppSettings.ets` 扩展发现页导航网格、条目页偏好、阅读与时间、交互与启动、网络与缓存共 14 项偏好及序列化校验；`PreferencesStore.ets` 新增 `LAST_TAB_INDEX`。
- `HttpClient.ets` 与 `WebDavSyncService.ets` 接入动态超时设置；`ResponseCacheStore.ets` 与 `ImmersiveHelper.ets` 接入缓存大小统计、时效判定与 `shouldSkipBackgroundRefresh`，应用至 `DiscoverViewModel`、`SubjectDetailViewModel` 与 `SubjectDetailSheets`。
- `LongTakeTransition.ets` 与 `Index.ets` 接入减弱动态效果（跳过卡片展开弹簧）及启动页签记忆；`BlogDetailPage` / `TopicDetailPage` / `SubjectDetailSheets` 接入独立长文阅读字号。
- `BangumiUnit.test.ets` 新增 `newSettingsRoundtripAndGridHelpersWork`（总计 18/18 通过）。
