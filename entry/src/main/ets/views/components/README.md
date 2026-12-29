# components

[English](./README_en.md)

## 概述
主 Tab、详情页与半模态共享的 ArkUI V2 复用组件集合：Bangumi Token 授权面板、代理感知网络图片加载器、官方 `@kit.UIDesignKit` 芯片/分段控件封装、沉浸安全下拉刷新、评分/章节/空错加载占位组件、同源分层应用图标、条目海报与排行卡片，以及带缓存的日志/帖子详情阅读抽屉。

## 接口
- `[AuthSheet.ets:AuthSheetContent]` — `@ComponentV2`，含 `@Event onClose`、`@Event onAuthChanged(message)`。
- `[BgmNetworkImage.ets:BgmNetworkImage]` — `@ComponentV2`，含 `@Param imgUrl`、`imgWidth`（`64`）、`imgHeight`（`64`）、`imgRadius`（`8`）、`fallbackIcon`、`fallbackIconSize`（`20`）。
- `[CommonComponents.ets:BgmNativeChipBar]` — 封装 `ChipGroupV2`（`@Param labels`、`selectedIndex`、`inTitleBar`、`horizontalSpace`、`verticalPadding`、`@Event onSelectIndex`）。
- `[CommonComponents.ets:BgmNativeSegmentControl]` — 封装 `CapsuleSegmentButtonV2`（`@Param labels`、`selectedIndex`、`@Event onSelectIndex`）。
- `[CommonComponents.ets:BgmImmersiveRefresh]` — 封装带顶部偏移指示层的 `Refresh`（`@Param refreshing`、`topOffset`、`@Event onRefresh`、`@BuilderParam content`）。
- `[CommonComponents.ets:BgmScoreBadge]` — `@ComponentV2`（`@Param score`、`rank`、`compact`）。
- `[CommonComponents.ets:BgmEpisodeGridCell]` — `@ComponentV2`（`@Param episode`、`@Event onTapEpisode`、`@Event onLongPressEpisode`）。
- `[CommonComponents.ets:BgmEpisodeActionSheetContent]` — `@ComponentV2`（`@Param episode`、`subjectTitle`、`showDiscussionAction`、`@Event onSelectStatus`、`onWatchUpTo`、`onOpenDiscussion`、`onClose`）。
- `[CommonComponents.ets:BgmLoadingView]` / `BgmSectionLoading` / `BgmErrorView` / `BgmEmptyView` — 整页与分板块状态占位组件。
- `[CommonComponents.ets:BgmAppIcon]` — `@ComponentV2`（`@Param iconSize = 48`、`iconRadius = 14`），叠层复用 `app.media.background` 与 `app.media.foreground`。
- `[SubjectCard.ets:SubjectPosterCard]` — `@ComponentV2`（`@Param subject`、`cardIdPrefix = 'cal'`、`@Event onTapSubject(subject, cardId)`）。
- `[SubjectCard.ets:SubjectRankRow]` — `@ComponentV2`（`@Param subject`、`displayOrder = 0`、`cardIdPrefix = 'rank'`、`@Event onTapSubject(subject, cardId)`）。
- `[SubjectDetailSheets.ets:SubjectBlogSheetContent]` — `@ComponentV2`（`@Param blogId`、`titleHint`、`authorHint`）。
- `[SubjectDetailSheets.ets:SubjectTopicSheetContent]` — `@ComponentV2`（`@Param topicId`、`topicType = 'subject'`、`titleHint`、`sourceHint`、`webUrl`）。

## 不变量
- `[AuthSheet.ets:AuthSheetContent]` — Token 输入框使用 `InputType.Password`；提交按钮仅在 `!isSubmitting && tokenInput.trim().length > 0` 时可用；仅当 `loginWithToken` 返回空错误串时清空输入并触发 `onAuthChanged`/`onClose`。
- `[BgmNetworkImage.ets:syncImage]` — 仅当 `imgUrl` 非空且 `HttpClient.isCustomProxyActive()` 为 `true` 时启用 `ProxyImageLoader` `PixelMap` 通路；异步回写校验 `this.imgUrl === targetUrl && pm !== null`。
- `[CommonComponents.ets:BgmNativeChipBar]` / `BgmNativeSegmentControl` — `ChipGroupV2` 仅在 `chipItems.length > 0` 时渲染（单选，仅 `inTitleBar` 为 `true` 时挂载 `buildTitleBarControlMaterial`，并通过 `@Monitor` 随主题/材质变化重建样式）；`CapsuleSegmentButtonV2` 仅在 `segmentItems.length >= 2` 时渲染。
- `[CommonComponents.ets:BgmImmersiveRefresh]` — 固定 `refreshOffset(64)`、`pullDownRatio(0.68)`、叠加层 `HitTestMode.None` 并按 `topOffset` 下移，`pullOffset <= 10` 时透明度为 `0`（刷新态为 `1`）。
- `[CommonComponents.ets:BgmEpisodeGridCell]` — 映射 `WATCHED`/`WISH`/`DROPPED`/`NOT_COLLECTED` 与放送状态，`DROPPED` 态叠加删除线（`LineThrough`）。
- `[CommonComponents.ets:BgmAppIcon]` — 在裁剪 `Stack` 内直接复用 `$r('app.media.background')` 与 `$r('app.media.foreground')`（零额外图片副本）。
- `[SubjectCard.ets:SubjectPosterCard]` / `SubjectRankRow` — 绑定元素 ID `${cardIdPrefix}_${subject.id}` 供一镜到底捕获；`SubjectPosterCard` 在 `doingCount > 0` 时优先展示在看人数；`SubjectRankRow` 仅在 `1 <= displayOrder <= 3` 时显示左上角名次角标。
- `[SubjectDetailSheets.ets:SubjectBlogSheetContent]` / `SubjectTopicSheetContent` — 使用 `loadSeq` 防竞态、缓存优先（`blog_detail_${id}` / `topic_detail_${topicType}_${id}`）、经 `shouldSkipBackgroundRefresh` 节流静默刷新，且仅在内容为空时展示错误。（注：`SubjectTopicSheetContent` 的 `@Monitor` 仅监听 `topicId`，未监听 `topicType`。）

## 副作用
- `[AuthSheet.ets:handleBindToken]` / `handleLogout` — 调用 `AppSessionStore.loginWithToken` / `logout` 并触发 `onAuthChanged`、`onClose`。
- `[BgmNetworkImage.ets:syncImage]` — 读取 `ProxyImageLoader.getCached` 并在未命中时触发异步 `ProxyImageLoader.load`。
- `[CommonComponents.ets:BgmEpisodeGridCell]` — 触发轻触感反馈、按压弹性动画（`setTimeout(..., 120)`）及 380ms `LongPressGesture`。
- `[SubjectDetailSheets.ets:SubjectBlogSheetContent]` / `SubjectTopicSheetContent` — 读写 `BangumiRepository` 缓存、读取 `ResponseCacheStore.getEntryAgeMinutes` 并请求 `fetchBlogDetail` / `fetchTopicDetail`。
- 各交互组件通过 `@Event` 回调向父视图/页面派发事件。

## 验证
- 构建验证：`hvigorw assembleHap`
- 静态检查：DevEco CodeLinter 与 `trap_scan.mjs`（本地 `.agents/skills/hmos-arkui-develop-skill/scripts/trap_scan.mjs`）。
