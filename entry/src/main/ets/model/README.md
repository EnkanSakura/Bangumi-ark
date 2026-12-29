# model

[English](./README_en.md)

## 概述
领域数据层，定义 `@ObservedV2` 应用与 WebDAV 设置模型（`AppSettings.ets`）、原始 API 数据结构/业务实体/时间胶囊归一化函数/路由参数接口（`BangumiModels.ets`），以及封装 Bangumi JSON API、Bangumi HTML 页面、Anitabi lite API、`ResponseCacheStore` 与 `PreferencesStore` 的无状态数据仓库（`BangumiRepository.ets`）。

## 接口
- `[AppSettings.ets:AppSettingsRaw]` / `[AppSettings.ets:WebDavConfigRaw]` — 可选字段的 JSON 序列化结构。
- `[AppSettings.ets:WebDavConfig]` — `serverUrl`、`username`、`password`、`fileName`、`toJson()`、`static fromJson(jsonStr)`、`isConfigured()`、`targetFileUrl()`。
- `[AppSettings.ets:AppSettings]` — 含 `@Trace` 设置字段的 `@ObservedV2` 类（代理、NSFW 过滤、站点域名、主题/材质/密度/语言、工作流/超展开/时间胶囊、发现页导航与频道、收藏自定义色、条目详情布局、阅读/时间、启动与网络/缓存）；静态常量 `DEFAULT_BASIC_NAV_KEYS`（10 项）与 `DEFAULT_SUBJECT_SECTION_KEYS`（7 项）；提供导航/条目板块/频道/收藏色/字号缩放/标题格式化/屏蔽词校验及 JSON 序列化（`toRaw`、`toJson`、`applyRaw`、`static fromJson`）。
- `[BangumiModels.ets:raw-api-interfaces]` — Bangumi/Anitabi 原始 JSON 与请求载荷接口（`BgmSubjectRaw`、`BgmCalendarDayRaw`、`BgmPagedSubjectsRaw`、`BgmEpisodeRaw`、`BgmCharacterDetailRaw`、`BgmPersonDetailRaw`、`BgmUserCollectionRaw`、`BgmSearchPayload`、`BgmCollectionUpdatePayload`、`BgmEpisodeUpdatePayload`、`BgmBatchEpisodeUpdatePayload`、`AnitabiSubjectRaw`、`BgmIndexMetaRaw` 等）。
- `[BangumiModels.ets:domain-entities]` — 核心领域实体类（`SubjectItem`、`CalendarDayGroup`、`EpisodeItem`、`CharacterItem`、`CharacterDetailData`、`StaffItem`、`PersonDetailData`、`SubjectCommentItem`、`RelatedSubjectItem`、`UserProfile`、`UserCollectionItem`、`LocalTrackedRecord`、`RakuenTopicItem`、`TopicReplyItem`、`TopicDetailData`、`EpisodeDiscussionData`、`PaginationInfo`、`TimelineEventItem`、`TimelinePageData`、`ChannelPageData`、`SubjectTopicItem`、`SubjectBoardData`、`SubjectReviewsPageData`、`AnitabiSubjectData`、`CatalogItem`、`CatalogDetailData`、`GroupItem`、`GroupDetailData`、`YearbookSection`、`BlogDetailData` 等）。
- `[BangumiModels.ets:CAPSULE_CATEGORY_OPTIONS]` / `[BangumiModels.ets:normalizeCapsuleCategory]` — 10 类时间胶囊筛选（`all`、`say`、`subject`、`progress`、`blog`、`mono`、`relation`、`group`、`wiki`、`index`）、`CapsuleScope = 'all' | 'friends' | 'self'`、`TimelineActorHint`、`TimelineTargetItem`。
- `[BangumiModels.ets:route-params]` — 13 个路由参数接口（`SubjectDetailRouteParam`、`TopicDetailRouteParam`、`EpisodeDetailRouteParam`、`CharacterDetailRouteParam`、`PersonDetailRouteParam`、`ChannelRouteParam`、`RankListRouteParam`、`NewSeasonRouteParam`、`TagBrowserRouteParam`、`BlogListRouteParam`、`CatalogDetailRouteParam`、`BlogDetailRouteParam`、`GroupDetailRouteParam`）。
- `[BangumiRepository.ets:RepoResponse<T>]` / `[BangumiRepository.ets:PagedResult<T>]` — 响应与分页包装类（`ok`、`data`、`errorMessage`、`statusCode`）。
- `[BangumiRepository.ets:BangumiRepository]` — 纯静态 API/HTML/缓存/持久化门面：
  - 日历与发现：`fetchCalendar`、`fetchRankedSubjects`、`searchSubjects`、`fetchNewSeasonSubjects`、`fetchSubjectsByTag`、`fetchChannelFeatured`、`fetchChannelPage`、`fetchTagCloud`、`fetchYearbook`。
  - 条目与实体：`fetchSubjectDetail`、`fetchSubjectEpisodes`、`fetchEpisodeDetail`、`fetchEpisodeDiscussion`、`fetchSubjectCharacters`、`fetchCharacterDetail`、`fetchCharacterSubjects`、`fetchCharacterPersons`、`fetchPersonDetail`、`fetchPersonSubjects`、`fetchPersonCharacters`、`fetchSubjectPersons`、`fetchSubjectComments`、`fetchSubjectBoard`、`fetchSubjectReviews`、`fetchSubjectBoardTopicsFull`、`fetchSubjectRelations`、`fetchAnitabiLandmarks`。
  - 用户与进度：`fetchMe`、`fetchUserCollections`、`fetchUserSubjectCollection`、`updateUserSubjectCollection`、`fetchUserSubjectEpisodes`、`updateUserEpisodeStatus`、`batchUpdateUserEpisodes`。
  - 社区与目录：`fetchRakuenTopics`、`fetchTopicDetail`、`fetchTimeline`、`fetchPublicTimeline`、`fetchCatalogList`、`fetchCatalogDetail`、`fetchBlogList`、`fetchBlogDetail`、`fetchGroupList`、`fetchGroupDetail`。
  - 本地缓存与首选项：`loadCachedJson`、`saveCachedJson`、`loadCachedSubjects`、`loadSearchHistory`、`saveSearchHistory`、`loadLocalTracked`、`saveLocalTracked`、`addOrUpdateLocalTracked`、`removeLocalTracked`。

## 不变量
- `[AppSettings.ets:WebDavConfig.isConfigured]` — 仅当去空白后的 `serverUrl` 以 `'http://'` 或 `'https://'` 开头时返回 `true`；空 `fileName` 默认回退 `'bangumi_hmos_backup.json'`。
- `[AppSettings.ets:AppSettings]` — 默认值包含 `proxyEnabled = false`、`proxyHost = ApiConstants.DEFAULT_PROXY_HOST`（`'127.0.0.1'`）、`proxyPort = ApiConstants.DEFAULT_PROXY_PORT`（`7890`）、`filterNsfw = true`、`siteDomain = 'bgm.tv'`、`autoHideBarsOnScroll = true`、`showUnairedEpisodes = true`、`enableGridHaptic = true`、`rememberLastTab = false`、`reduceMotion = false`。
- `[AppSettings.ets:AppSettings.applyRaw]` — 所有反序列化字段均按白名单/范围清洗；`removeBasicNav` 与 `toggleChannelEnabled` 禁止清空启用列表（`toggleSubjectSection` 允许为空）；`addFavoriteColor` 经 `ThemePalette.normalizeHex` 规范化、去重并上限 12 色；`webBaseUrl()` 仅允许 `bgm.tv`、`bangumi.tv`、`chii.in`。
- `[BangumiModels.ets:normalizeCapsuleCategory]` — 未知分类键回退 `'all'`。
- `[BangumiModels.ets:EpisodeItem.displayNumber]` — `epType === 1` 时返回 `'SP' + sort`，否则返回 `epNumber > 0 ? epNumber : sort`；`isAired()` 将 `airDate` 与本地 `YYYY-MM-DD` 比较（`airDate.length < 10` 时返回 `true`）。
- `[BangumiRepository.ets:currentSettings]` — 每次调用动态读取 `PrefKeys.APP_SETTINGS`（不持有设置缓存）。
- `[BangumiRepository.ets:fetchCalendar]` / `fetchRankedSubjects` / `searchSubjects` / `fetchNewSeasonSubjects` / `fetchSubjectsByTag` — `settings.filterNsfw` 为 `true` 时客户端过滤 `nsfw` 条目；POST 搜索接口同时附加 `filter.nsfw = false`。
- `[BangumiRepository.ets:batchUpdateUserEpisodes]` — 优先批量 `PATCH`，失败后回退顺序 `PUT`（最多前 `Math.min(episodeIds.length, 24)` 集）。
- `[BangumiRepository.ets:fetchUserSubjectCollection]` — HTTP `404` 视为成功并返回 `ok = true, data = null`。
- `[BangumiRepository.ets:fetchTimeline]` — `'all'` 范围强制传空 Cookie `''` 且 `hasMore = false`；`'friends'` 拦截空 Cookie 与游客 HTML 返回 `401`（并在 `page > 1` 检测中途失效）；`'self'` 拦截空用户名返回 `401`、用户不存在 HTML 返回 `404`。
- `[BangumiRepository.ets:fetchChannelPage]` — `friends` 为空且 `fallbackToPublic` 为 `true` 时回退拉取最多 14 条全站 `'subject'` 动态（标记 `friendsFromFallback = true`）。
- `[BangumiRepository.ets:fetchSubjectReviews]` — 强制 `hasMore = items.length > 0 && pager.hasMore && currentPage < totalPages`。
- `[BangumiRepository.ets:fetchCatalogDetail]` — 优先请求 JSON `/v0/indices/:id` 与 `/subjects`，失败或均为空时回退抓取 HTML `/index/:id`。
- `[BangumiRepository.ets:cache_write_behavior]` — 仅 `fetchYearbook`、`fetchCatalogDetail`、`fetchBlogDetail`、`fetchGroupDetail` 自动写入 `ResponseCacheStore`（缓存读取及其他键由调用方控制）；仅 `fetchTimeline` 与 `fetchPublicTimeline` 透传 HTTP/鉴权 `statusCode`。
- `[BangumiRepository.ets:loadCachedSubjects]` / `loadLocalTracked` — 丢弃 `id <= 0` / `subjectId <= 0` 的异常记录；`addOrUpdateLocalTracked` 自动写入 `updatedAt = Date.now()`。

## 副作用
- `[BangumiRepository.ets:HttpClient]` — 向 `ApiConstants.API_BASE` 与 `https://api.anitabi.cn/bangumi/${subjectId}/lite` 发送 JSON 请求，向 `AppSettings.webBaseUrl()` 发送 HTML GET 请求。
- `[BangumiRepository.ets:ResponseCacheStore]` — 读写沙箱 JSON 缓存键（`yearbook_${year}`、`cat_detail_${catalogId}`、`blog_detail_${blogId}`、`group_detail_${groupSlug}` 及 `saveCachedJson` 传入键）。
- `[BangumiRepository.ets:PreferencesStore]` — 读取 `APP_SETTINGS`、`SEARCH_HISTORY`、`LOCAL_TRACKED`；写入 `SEARCH_HISTORY` 与 `LOCAL_TRACKED`。
- `[AppSettings.ets:AppSettings]` — 变更方法原地更新 `@Trace` 属性与数组引用以触发 ArkUI V2 观察刷新。
- `[BangumiModels.ets:EpisodeItem.isAired]` — 读取本地时钟 `new Date()`。

## 验证
- DevEco Studio Local Test（Hypium）：运行 `entry/src/test/BangumiUnit.test.ets`（覆盖 `AppSettings`、`WebDavConfig` 与模型归一化）。
- 构建验证：`hvigorw assembleHap`
