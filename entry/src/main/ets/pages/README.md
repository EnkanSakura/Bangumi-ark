# pages

[English](./README_en.md)

## 概述
根导航容器（`Index.ets`）与 19 个在 `router_map.json` 中注册的 `HdsNavDestination` 二级页面，覆盖条目/单集/角色/人物/话题/日志/目录/小组详情、频道聚合、排行榜、新番季表、标签浏览、年度年鉴、搜索、ArkWeb Cookie 登录与设置页。

## 接口
- `[Index.ets:Index]` — 私有 `@Entry @ComponentV2` 根容器，托管 `HdsNavigation`、`WithTheme`、自适应侧边栏 `SideRail`（`lg`）或悬浮 `HdsTabs`（`sm`/`md`）、`LongTakeTransitionManager` 接线、五大主 Tab 视图与路由分发器（`openSubjectDetail`、`openSearch`、`openSettings`、`openChannel`、`openBasicFunction`、`openTopicDetail`、`openCapsuleTarget`、`openWebLogin`、`openEpisodeDiscussion`）。
- `[SubjectDetailPage.ets:SubjectDetailPageBuilder]` — 单栏/双栏（`contentWidthVp >= 720`）条目详情页，包含 9 个独立加载板块、右滑详情提示（`RightSwipeHintWrap`）、`LongTakeTarget` 入退场回调与 4 个独立 `.bindSheet` 锚点（板块详情、收藏编辑、单集操作、日志/帖子阅读器）。
- `[SettingsPage.ets:SettingsPageBuilder]` — 含实时搜索过滤的 7 组 `ListItemGroup` 概览（`外观`、`文字与语言`、`内容偏好`、`页面模块`、`系统与网络`、`同步与账户`、`关于`）与 15 个分类 `.bindSheet` 面板（含 `HdsColorPicker` 主题色、界面、语言/阅读、NSFW/屏蔽词、发现/频道、条目详情、时间胶囊、进度、超展开、启动、网络/代理/诊断、媒体缓存、Token/Cookie、JSON/WebDAV 同步、重置清理）。
- `[WebLoginPage.ets:WebLoginPageBuilder]` — 内置 ArkWeb 登录页（加载 `${webBaseUrl()}/login`），提供手动同步 Cookie 与清空 Cookie 控件。
- 列表与浏览页面（均导出 `*PageBuilder`）：`[ChannelPage.ets:ChannelPageBuilder]`、`[RankListPage.ets:RankListPageBuilder]`、`[NewSeasonPage.ets:NewSeasonPageBuilder]`、`[CatalogListPage.ets:CatalogListPageBuilder]`、`[CatalogDetailPage.ets:CatalogDetailPageBuilder]`、`[YearbookPage.ets:YearbookPageBuilder]`、`[TagBrowserPage.ets:TagBrowserPageBuilder]`、`[BlogListPage.ets:BlogListPageBuilder]`、`[GroupListPage.ets:GroupListPageBuilder]`、`[GroupDetailPage.ets:GroupDetailPageBuilder]`、`[SearchPage.ets:SearchPageBuilder]`。
- 阅读与实体详情页面（均导出 `*PageBuilder`）：`[BlogDetailPage.ets:BlogDetailPageBuilder]`、`[TopicDetailPage.ets:TopicDetailPageBuilder]`、`[EpisodeDetailPage.ets:EpisodeDetailPageBuilder]`、`[CharacterDetailPage.ets:CharacterDetailPageBuilder]`、`[PersonDetailPage.ets:PersonDetailPageBuilder]`。

## 不变量
- `[Index.ets:showSideRail]` — 仅在 `!session.hasBottomTabBar() && navStackDepth === 0` 时展示 `SideRail`（宽 `168 + leftAvoidWidth`）；通过 `navStack.setInterception`（`willShow`/`didShow`）与 `HdsNavigation.onNavBarStateChange` 同步 `navStackDepth`，并在回到根页或断点切换时调用 `resetTitleBarAndBars()`。
- `[Index.ets:shouldEnableDynamicHide]` — Tab 4（时光机）及 80ms `titleBarResetPulse` 期间禁用 `dynamicHideTitleBar`；其余情况按 `autoHideBarsOnScroll` 绑定 `hideTitleArea` 与 `hideBottomBuilder`（`hideStatusBar: false`、`HideMode.SCROLL_UP`、`hideOffset: 0`、`hideRatio: 1.0`）。
- `[WebLoginPage.ets:Web]` — 始终不开启 `setWebDebuggingAccess`，设置 `mixedMode(MixedMode.None)`，仅针对 `session.settings.webBaseUrl()` 手动同步 Cookie 且永不打印 Cookie 值。
- `[SubjectDetailPage.ets:buildOverlaySheetOptions]` — `SheetType.SIDE` 下强制 `dragBar: false, showClose: false, width: 440` 并配自定义安全区顶栏；其余形态使用 `dragBar: true, showClose: true` 与 `sheetDetentOrder()`；4 组 `.bindSheet` 挂载在独立 0×0 兄弟 `Column` 上；`runLongTakeEnter`/`Exit` 在结束或异常时均复位状态并调用 `onComplete()`。
- `[SettingsPage.ets:SettingsToggleBlock]` / `SettingsSegmentBlock` — 标签与说明文字严格位于交互控件（`Toggle`、`BgmNativeSegmentControl`、按钮、输入框）上方；自定义 Hex 与 `HdsColorPicker` 修改仅更新 `customHexDraft`，确认后才应用；`webDavBusy` 期间禁用全部 WebDAV 按钮。
- 响应式居中限宽：11 个列表/网格页在 `isContentWide()` 时切双列（`GroupListPage` 为 2/3/4 列）并按 `CONTENT_MAX_WIDTH_GRID`（`1040vp`）居中；5 个阅读/实体详情页按 `CONTENT_MAX_WIDTH_READ`（`760vp`）居中；`SettingsPage` 按 `CONTENT_MAX_WIDTH_SETTINGS`（`860vp`）居中；左右边距均不小于 `leftAvoidWidth`/`rightAvoidWidth`。
- 全部 `HdsNavDestination` 页面统一接入 `ImmersiveHelper.buildTitleBarStyle`、`bindToScrollable`、`withTheme({ enableThemeColorMode: true })`、`EdgeEffect.Spring({ alwaysEnabled: true })` 及出错保留数据的缓存优先策略。
- 代码实读中记录的既有细节：`GroupDetailPage` 未包 `BgmImmersiveRefresh` 但空态提示语提及下拉刷新；`TagBrowserPage` 切换频道时未清空 `searchText`/`total` 且空 `cardId` 未调用 `clearPending()`；`YearbookPage` 快速切换年份时缺少请求序列守卫；`RankListPage` 在加载结束且列表为空时未渲染空态视图。

## 副作用
- `[Index.ets:Index]` — 持久化 `LAST_TAB_INDEX`、维护 `titleBarResetTimer`（`setTimeout`）、一镜到底期间锁/解 `HdsNavigation.enabled`、同步 `LongTakeTransitionManager` 宿主原点与 `session.syncContentWidth`、在设置/鉴权变化时刷新 ViewModel 并操作 `navStack`。
- `[WebLoginPage.ets:WebLoginPage]` — 读写/清理 `webview.WebCookieManager` Cookie、更新 `PrefKeys.WEB_COOKIE`、加载远程登录页并提示 Toast。
- `[SettingsPage.ets:SettingsPage]` — 持久化设置与 WebDAV 配置、执行 Token 登录/登出、并发调用 `HttpClient.pingUrl` 诊断、导入/导出 JSON 备份（剪贴板 + 沙箱文件）、调用 WebDAV `testConnection`/`uploadBackup`/`downloadBackup`、清理缓存/个人数据并触发触感与 Toast。
- 浏览与详情页面 — 读写 `BangumiRepository` 缓存、经 ViewModel 或 `BangumiRepository` 发起网络请求、捕获卡片坐标至 `LongTakeTransitionManager`、拉起外部浏览器（`SubjectDetailPage`）、触发触感/Toast 并推入 `navPathStack`。

## 验证
- 构建验证：`hvigorw assembleHap`
- 静态与运行时验证：`trap_scan.mjs`、CodeLinter 及模拟器 `sm`/`md`/`lg`、深浅色、页面跳转与 `.bindSheet` 定向截图验证。
