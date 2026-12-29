# viewmodel

[English](./README_en.md)

## 概述
ArkUI V2 `@ObservedV2` 状态层，包含全局会话/主题/响应式断点单例（`AppSessionStore.ets`）与 12 个功能 ViewModel，实现缓存优先水合、分板块独立加载、请求版本防竞态丢弃过期响应、单集乐观更新与失败回滚，以及云端/本地追踪管理。

## 接口
- `[AppSessionStore.ets:WindowBreakpoint]` / `[AppSessionStore.ets:WindowHeightBreakpoint]` — `'sm' | 'md' | 'lg'`。
- `[AppSessionStore.ets:AppSessionStore]` — 单例（`getInstance()`），持有 `@Trace` 鉴权、用户、设置、四向避让区（`top/bottom/left/right`）、窗口/内容区尺寸与断点、`progressVersion`、`settingsVersion`、`barsHidden`、`isSystemDark`、`activeCustomTheme`；静态方法 `resolveWidthBreakpoint`、`resolveHeightBreakpoint`、`computeCutoutEdgeInsetPx`；布局查询 `isWideScreen`、`isLargeScreen`、`isShortHeight`、`isContentWide`、`isContentLarge`、`hasBottomTabBar`、`isSubjectDualPane`、`sheetPreferType`、`sheetDetentOrder`；生命周期/主题/存储/鉴权/备份/缓存与外链动作。
- `[DiscoverViewModel.ets:ChannelFeaturedSectionVM]` / `[DiscoverViewModel.ets:DiscoverViewModel]` — 每日放送（`calendarDays`、`@Computed currentDaySubjects`）与有序频道注目（`syncChannelOrder`、`ensureLoaded`、`refreshAll`、`reloadEnabledChannelsIfNeeded`、`loadCalendar`、`loadAllChannels`、`loadSingleChannel`、`selectWeekday`）。
- `[ChannelViewModel.ets:ChannelViewModel]` — 频道聚合数据加载（`load(slug, force?)`、`refresh()`）。
- `[TimeCapsuleViewModel.ets:CapsuleFeedState]` / `[TimeCapsuleViewModel.ets:TimeCapsuleViewModel]` — 3 范围（`all`/`friends`/`self`）× 10 分类，`friends`/`self` 支持分页（`ensureLoaded`、`selectCategory`、`selectCategoryByIndex`、`selectScope`、`onAuthStateChanged`、`refresh`、`loadFeed`、`loadMore`）。
- `[ProgressViewModel.ets:ProgressSubjectCardVM]` / `[ProgressViewModel.ets:ProgressFilterState]` / `[ProgressViewModel.ets:ProgressViewModel]` — 云端（`doing`/`wish`/`on_hold`）与游客本地追番进度（`ensureLoaded`、`refresh`、`selectFilter`、`selectFilterByIndex`、`loadProgress`、`importTodayPopularAnime`、`toggleEpisode`、`watchNextEpisode`、`setEpisodeStatus`、`watchUpToEpisode`、`removeLocalCard`）。
- `[RakuenViewModel.ets:RakuenChannelState]` / `[RakuenViewModel.ets:RakuenViewModel]` — 5 频道话题流（`all`/`group`/`subject`/`ep`/`mono`），含屏蔽词与关键词过滤（`visibleTopicsFor`、`ensureLoaded`、`refresh`、`selectChannel`、`selectChannelByIndex`、`updateKeyword`、`loadTopicsFor`）。
- `[TimelineViewModel.ets:TimelineFeedState]` / `[TimelineViewModel.ets:TimelineViewModel]` — 5×5 类型 × 状态云端收藏矩阵与游客本地追踪摘要（`ensureLoaded`、`selectMineStatusByIndex`、`selectMineSubjectTypeByIndex`、`refresh`、`refreshLocalSummary`、`loadMineCollections`、`loadFeed`）。
- `[SearchViewModel.ets:SearchViewModel]` — 分页搜索、历史记录与热搜建议（`@Computed hasMore`、`init`、`updateKeyword`、`selectType`、`selectSort`、`searchByPreset`、`clearHistory`、`submitSearch`）。
- `[SubjectDetailViewModel.ets:SubjectDetailViewModel]` — 9 板块并发加载器、评分分布离散度（`@Computed ratingStdDev`/`ratingVariance`、`computeStdDev`、`controversyLabel`、`ratingPercent`）、分页日志与全量帖子抽屉（`openReviewsSheet`、`loadMoreReviews`、`retryReviews`、`openTopicsSheet`）、云端/本地收藏与章节操作（`toggleLocalTrack`、`saveLocalTrack`、`saveCloudCollection`、`toggleEpisodeWatched`、`setEpisodeStatus`、`watchUpToEpisode`）。
- `[CharacterDetailViewModel.ets:CharacterDetailViewModel]` / `[PersonDetailViewModel.ets:PersonDetailViewModel]` — 3 板块并发缓存加载器（`load`、`toggleSummary`）。
- `[EpisodeDetailViewModel.ets:EpisodeDetailViewModel]` / `[TopicDetailViewModel.ets:TopicDetailViewModel]` — 缓存优先讨论加载器（`load`）。

## 不变量
- `[AppSessionStore.ets:resolveWidthBreakpoint]` — 宽度断点：`>= 840vp -> 'lg'`、`>= 600vp -> 'md'`、其余 `'sm'`；高度断点：`ratio = h/w`，`< 0.8 -> 'sm'`、`< 1.2 -> 'md'`、其余 `'lg'`（非正尺寸默认 `'lg'`）。
- `[AppSessionStore.ets:layoutQueries]` — `hasBottomTabBar()` 为 `windowBreakpoint !== 'lg'`；`isSubjectDualPane()` 为 `contentWidthVp >= 720`；`sheetPreferType(preferSideOnLarge)` 在窄屏返回 `BOTTOM`，在 `preferSideOnLarge && isContentLarge()` 时返回 `SIDE`，否则返回 `CENTER`。
- `[AppSessionStore.ets:computeCutoutEdgeInsetPx]` — `edgeSizePx <= 0` 返回 `0`，计算前/后边缘偏移量并在超过 `axisSizePx / 3` 时回退 `edgeSizePx`。
- `[AppSessionStore.ets:syncSystemBarColor]` — 在 `mainWindow === null` 或 `deviceInfo.deviceType === '2in1'` 时直接跳过。
- `[AppSessionStore.ets:clearAllPersonalData]` — 清除鉴权、Cookie、本地追踪、搜索历史、图片缓存与 API 计数，但**不**调用 `ResponseCacheStore.clearAll()`（区别于 `clearApiJsonCache` / `clearAllCaches`）。
- `[DiscoverViewModel.ets:loadAllChannels]` / `[SubjectDetailViewModel.ets:load]` — 优先水合缓存、出错或返回空时保留既有数据，并通过 `ImmersiveHelper.shouldSkipBackgroundRefresh` 决定是否跳过后台静默刷新。
- `[SubjectDetailViewModel.ets:loadSeq]` / `[ProgressViewModel.ets:loadCloudProgress]` / `[RakuenViewModel.ets:loadTopicsFor]` / `[TimeCapsuleViewModel.ets:loadFeed]` / `[TimelineViewModel.ets:loadFeed]` — 递增序列号丢弃过期响应；`Progress` 与 `SubjectDetail` 章节变更以 `card.isSyncing` 防重入、先乐观更新并在云端失败时回滚（`SubjectDetail` 在云端改单集前还会将 `NONE` 提升为 `DOING`）。
- `[TimeCapsuleViewModel.ets:loadMore]` — `'all'` 范围永不分页（`hasMore` 强制为 `false`）；`'friends'` 校验 `hasWebCookie`，`'self'` 校验 `currentUser.username`；追加页按 ID 去重。
- `[SearchViewModel.ets:submitSearch]` — 固定 `pageSize = 20`，历史记录去重并上限 10 条。
- `[TimelineViewModel.ets:feedStates]` — 固定 5×5 展平矩阵；越界下标钳制至 `0`；`progressVersion` 或登录用户变更时重载。
- `[CharacterDetailViewModel.ets:load]` / `[PersonDetailViewModel.ets:load]` / `[SubjectDetailViewModel.ets:load]` — 通过 `Promise.all` 并发请求各独立板块，单一接口失败不阻塞其他板块。

## 副作用
- `[AppSessionStore.ets:AppSessionStore]` — 读写/移除 `PreferencesStore` 全部 11 个键；调用 `HttpClient.setTimeouts`、`ThemeControl.setDefaultTheme`、`setColorMode`、`setWindowSystemBarProperties`、`abilityContext.startAbility`（外部浏览器）、`ProxyImageLoader.clearCache()`、`ResponseCacheStore.clearAll()` 与 `BangumiRepository.fetchMe`；递增 `progressVersion` / `settingsVersion`。
- 各功能 ViewModel — 通过 `BangumiRepository.loadCachedJson`/`saveCachedJson` 读写 `ResponseCacheStore`、读取 `ResponseCacheStore.getEntryAgeMinutes`、发起 Bangumi/Anitabi 网络请求、更新 `LOCAL_TRACKED` 与 `SEARCH_HISTORY` 并调用 `AppSessionStore.setBarsHidden(false)` / `notifyProgressChanged()`。

## 验证
- DevEco Studio Local Test（Hypium）：运行 `entry/src/test/BangumiUnit.test.ets`（覆盖 `AppSessionStore` 断点/挖孔/半模态类型与 `SubjectDetailViewModel` 评分离散度）。
- 构建验证：`hvigorw assembleHap`
