# views

[English](./README_en.md)

## 概述
挂载于 `pages/Index.ets` 的五大主 Tab 视图：发现（每日放送、可配置基本功能网格与各频道注目横滑）、时间胶囊（按范围与分类组织的 `Swiper` 动态流）、进度（云端多筛选 `Swiper` 或游客本地追番卡片）、超展开（多频道社区话题 `Swiper`）以及时光机（个人资料头卡、云端收藏 `Swiper` 或本地追踪存档）。

## 接口
- `[DiscoverTabView.ets:BasicNavEntry]` / `[DiscoverTabView.ets:BASIC_NAV_CATALOG]` — 10 项可配置基本功能入口（`rank`、`new_season`、`catalog`、`yearbook`、`tags`、`blog`、`group`、`search`、`rakuen`、`timeline`）。
- `[DiscoverTabView.ets:DiscoverTabView]` — `@ComponentV2`，`@Param vm: DiscoverViewModel`、`scroller`、`topContentOffset`；`@Event onOpenSubject`、`onOpenSearch`（已声明但当前未调用）、`onOpenChannel`、`onOpenBasicFunction`。
- `[TimeCapsuleTabView.ets:TimeCapsuleTabView]` — `@ComponentV2`，`@Param vm: TimeCapsuleViewModel`、`scrollers`、`topContentOffset`；`@Event onOpenTarget`、`onOpenLogin`、`onOpenSettings`。
- `[TimeCapsuleTabView.ets:buildSubjectStubFromTarget]` — 将 `TimelineTargetItem` 转为 `SubjectItem` 占位的导出辅助函数。
- `[ProgressTabView.ets:ProgressTabView]` — `@ComponentV2`，`@Param vm: ProgressViewModel`、`scrollers`、`topContentOffset`；`@Event onOpenSubject`、`onOpenEpisodeDiscussion`；挂载单集操作 `.bindSheet`。
- `[RakuenTabView.ets:RakuenTabView]` — `@ComponentV2`，`@Param vm: RakuenViewModel`、`scrollers`、`topContentOffset`；`@Event onOpenTopic`。
- `[TimelineTabView.ets:TimelineTabView]` — `@ComponentV2`，`@Param vm: TimelineViewModel`、`scrollers`、`topContentOffset`；`@Event onOpenSubject`、`onOpenSettings`。
- 子目录组件：[components](./components/README.md) — 共享授权面板、代理图片、原生芯片/分段/刷新/章节组件、分层图标、条目卡片与详情阅读抽屉。

## 不变量
- `[DiscoverTabView.ets:navColumnsCount]` — 满足 `isContentLarge() || (isLargeScreen() && contentWidthVp >= 680)` 时单行铺满 `activeCount` 列，否则按 `discoverBasicNavColumns` 取 4 或 5 列；`hasAutoScrolledWeekday` 保证每次挂载至多自动居中星期条一次；频道注目数量由 `resolveFeaturedCount(contentBreakpoint)` 决定。
- `[TimeCapsuleTabView.ets:CapsuleCategoryPage]` — `'friends'` 范围以 `hasWebCookie` 为门槛，`'self'` 以 `currentUser.username` 为门槛；`onReachEnd` 仅在 `hasMore`、空闲、`!needsLogin` 且无 `loadMoreError` 时调用 `vm.loadMore`；`resolveEventTargets` 按固定优先级回退目标类型（blog → topic → person → character → catalog → group → subject → relation）。
- `[ProgressTabView.ets:ProgressTabView]` — 仅在 `isLoggedIn && currentUser.username.length > 0` 时渲染多筛选云端 `Swiper`，否则渲染单页本地模式；单卡内联章节格子上限 24（`+N 全部` 跳转详情）；`hasCards() && isContentWide()` 时切双列；执行异步状态操作前先快照 `activeCard`/`activeEpisode` 并关闭抽屉。
- `[RakuenTabView.ets:RakuenChannelPage]` — `replyCount >= 20` 时高亮回复角标；`hasVisibleTopics() && isContentWide()` 时切双列；忽略非当前激活 `Swiper` 页的 `onDidScroll`。
- `[TimelineTabView.ets:TimelineTabView]` — `isShortHeight() || isContentWide()` 时使用紧凑头卡；`contentWidthVp < 360`（`'comfortable'` 密度下 `< 390`）时筛选栏纵向堆叠；`contentWidthVp >= 720` 时分段控件限宽 `520vp`；登录态 `Swiper` 与本地存档 `List` 在 `isContentWide()` 时切双列。
- 所有可滚动页签页均忽略非当前激活页的 `onDidScroll`，并通过 `ScrollHideDetector` 更新 `session.setBarsHidden(hidden)` 实现上滑隐显。

## 副作用
- 生命周期（`aboutToAppear`）调用 `vm.ensureLoaded()` 并同步 `Swiper` 下标；`@Monitor` 在外部下标变化时调用 `swiperController.changeIndex(targetIdx, true)`。
- 下拉刷新、重试、分页（`onReachEnd`）、星期/筛选/搜索控件以及章节点击/长按会调用 ViewModel 网络/缓存/持久化方法，触发触感反馈并弹出 `promptAction` Toast。
- 滚动回调通过 `ScrollHideDetector` 修改 `AppSessionStore.barsHidden`；卡片/行/话题/入口点击通过 `@Event` 通知 `pages/Index.ets` 执行跳转。

## 验证
- 构建验证：`hvigorw assembleHap`
- 静态与运行时验证：`trap_scan.mjs`、CodeLinter 及模拟器页签切换/滚动隐显/横滑定向验证。
