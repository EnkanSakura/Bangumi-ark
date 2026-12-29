# model

## Overview
Domain data layer defining `@ObservedV2` application and WebDAV settings (`AppSettings.ets`), raw API shapes, domain entities, capsule normalization, and route parameter interfaces (`BangumiModels.ets`), plus the central stateless repository wrapping Bangumi JSON API, Bangumi HTML pages, Anitabi lite API, `ResponseCacheStore`, and `PreferencesStore` (`BangumiRepository.ets`).

## Interface
- `[AppSettings.ets:AppSettingsRaw]` / `[AppSettings.ets:WebDavConfigRaw]` — Serialized optional-field JSON shapes.
- `[AppSettings.ets:WebDavConfig]` — `serverUrl`, `username`, `password`, `fileName`, `toJson()`, `static fromJson(jsonStr)`, `isConfigured()`, `targetFileUrl()`.
- `[AppSettings.ets:AppSettings]` — `@ObservedV2` class with `@Trace` settings covering proxy, NSFW filter, site domain, theme/material/density/language, workflow/rakuen/capsule, discover nav & channels, favorite custom colors, subject detail layout, reader/time, startup, and network/cache; static `DEFAULT_BASIC_NAV_KEYS` (10 keys), `DEFAULT_SUBJECT_SECTION_KEYS` (7 keys); mutator/query helpers for nav, subject sections, channels, favorite colors, layout scaling, title formatting, topic blocking, and JSON serialization (`toRaw`, `toJson`, `applyRaw`, `static fromJson`).
- `[BangumiModels.ets:raw-api-interfaces]` — Bangumi/Anitabi raw JSON and request payload interfaces (`BgmSubjectRaw`, `BgmCalendarDayRaw`, `BgmPagedSubjectsRaw`, `BgmEpisodeRaw`, `BgmCharacterDetailRaw`, `BgmPersonDetailRaw`, `BgmUserCollectionRaw`, `BgmSearchPayload`, `BgmCollectionUpdatePayload`, `BgmEpisodeUpdatePayload`, `BgmBatchEpisodeUpdatePayload`, `AnitabiSubjectRaw`, `BgmIndexMetaRaw`, etc.).
- `[BangumiModels.ets:domain-entities]` — Core entity classes (`SubjectItem`, `CalendarDayGroup`, `EpisodeItem`, `CharacterItem`, `CharacterDetailData`, `StaffItem`, `PersonDetailData`, `SubjectCommentItem`, `RelatedSubjectItem`, `UserProfile`, `UserCollectionItem`, `LocalTrackedRecord`, `RakuenTopicItem`, `TopicReplyItem`, `TopicDetailData`, `EpisodeDiscussionData`, `PaginationInfo`, `TimelineEventItem`, `TimelinePageData`, `ChannelPageData`, `SubjectTopicItem`, `SubjectBoardData`, `SubjectReviewsPageData`, `AnitabiSubjectData`, `CatalogItem`, `CatalogDetailData`, `GroupItem`, `GroupDetailData`, `YearbookSection`, `BlogDetailData`, etc.).
- `[BangumiModels.ets:CAPSULE_CATEGORY_OPTIONS]` / `[BangumiModels.ets:normalizeCapsuleCategory]` — 10 time-capsule categories (`all`, `say`, `subject`, `progress`, `blog`, `mono`, `relation`, `group`, `wiki`, `index`), `CapsuleScope = 'all' | 'friends' | 'self'`, `TimelineActorHint`, `TimelineTargetItem`.
- `[BangumiModels.ets:route-params]` — 13 route param interfaces (`SubjectDetailRouteParam`, `TopicDetailRouteParam`, `EpisodeDetailRouteParam`, `CharacterDetailRouteParam`, `PersonDetailRouteParam`, `ChannelRouteParam`, `RankListRouteParam`, `NewSeasonRouteParam`, `TagBrowserRouteParam`, `BlogListRouteParam`, `CatalogDetailRouteParam`, `BlogDetailRouteParam`, `GroupDetailRouteParam`).
- `[BangumiRepository.ets:RepoResponse<T>]` / `[BangumiRepository.ets:PagedResult<T>]` — Response and pagination wrappers (`ok`, `data`, `errorMessage`, `statusCode`).
- `[BangumiRepository.ets:BangumiRepository]` — Static-only API/HTML/cache/persistence facade covering:
  - Calendar & discovery: `fetchCalendar`, `fetchRankedSubjects`, `searchSubjects`, `fetchNewSeasonSubjects`, `fetchSubjectsByTag`, `fetchChannelFeatured`, `fetchChannelPage`, `fetchTagCloud`, `fetchYearbook`.
  - Subjects & entities: `fetchSubjectDetail`, `fetchSubjectEpisodes`, `fetchEpisodeDetail`, `fetchEpisodeDiscussion`, `fetchSubjectCharacters`, `fetchCharacterDetail`, `fetchCharacterSubjects`, `fetchCharacterPersons`, `fetchPersonDetail`, `fetchPersonSubjects`, `fetchPersonCharacters`, `fetchSubjectPersons`, `fetchSubjectComments`, `fetchSubjectBoard`, `fetchSubjectReviews`, `fetchSubjectBoardTopicsFull`, `fetchSubjectRelations`, `fetchAnitabiLandmarks`.
  - User & progress: `fetchMe`, `fetchUserCollections`, `fetchUserSubjectCollection`, `updateUserSubjectCollection`, `fetchUserSubjectEpisodes`, `updateUserEpisodeStatus`, `batchUpdateUserEpisodes`.
  - Community & catalogs: `fetchRakuenTopics`, `fetchTopicDetail`, `fetchTimeline`, `fetchPublicTimeline`, `fetchCatalogList`, `fetchCatalogDetail`, `fetchBlogList`, `fetchBlogDetail`, `fetchGroupList`, `fetchGroupDetail`.
  - Local cache & prefs: `loadCachedJson`, `saveCachedJson`, `loadCachedSubjects`, `loadSearchHistory`, `saveSearchHistory`, `loadLocalTracked`, `saveLocalTracked`, `addOrUpdateLocalTracked`, `removeLocalTracked`.

## Invariants
- `[AppSettings.ets:WebDavConfig.isConfigured]` — Returns `true` only when trimmed `serverUrl` starts with `'http://'` or `'https://'`; blank `fileName` defaults to `'bangumi_hmos_backup.json'`.
- `[AppSettings.ets:AppSettings]` — Defaults include `proxyEnabled = false`, `proxyHost = ApiConstants.DEFAULT_PROXY_HOST` (`'127.0.0.1'`), `proxyPort = ApiConstants.DEFAULT_PROXY_PORT` (`7890`), `filterNsfw = true`, `siteDomain = 'bgm.tv'`, `autoHideBarsOnScroll = true`, `showUnairedEpisodes = true`, `enableGridHaptic = true`, `rememberLastTab = false`, `reduceMotion = false`.
- `[AppSettings.ets:AppSettings.applyRaw]` — Sanitizes every serialized field against allowlists/ranges; `removeBasicNav` and `toggleChannelEnabled` forbid emptying their enabled lists (whereas `toggleSubjectSection` allows empty); `addFavoriteColor` normalizes via `ThemePalette.normalizeHex`, deduplicates, and caps at 12 colors; `webBaseUrl()` allows only `bgm.tv`, `bangumi.tv`, `chii.in`.
- `[BangumiModels.ets:normalizeCapsuleCategory]` — Unknown keys fall back to `'all'`.
- `[BangumiModels.ets:EpisodeItem.displayNumber]` — Returns `'SP' + sort` when `epType === 1`, else `epNumber > 0 ? epNumber : sort`; `isAired()` compares `airDate` against local `YYYY-MM-DD` (returns `true` if `airDate.length < 10`).
- `[BangumiRepository.ets:currentSettings]` — Reads `PrefKeys.APP_SETTINGS` fresh on each call (no cached settings copy).
- `[BangumiRepository.ets:fetchCalendar]` / `fetchRankedSubjects` / `searchSubjects` / `fetchNewSeasonSubjects` / `fetchSubjectsByTag` — Filter `nsfw` client-side when `settings.filterNsfw` is `true`; POST search endpoints also send `filter.nsfw = false`.
- `[BangumiRepository.ets:batchUpdateUserEpisodes]` — Tries bulk `PATCH` first; on failure falls back to sequential `PUT` calls capped at `Math.min(episodeIds.length, 24)`.
- `[BangumiRepository.ets:fetchUserSubjectCollection]` — Maps HTTP `404` to `ok = true, data = null`.
- `[BangumiRepository.ets:fetchTimeline]` — Scope `'all'` strictly passes empty cookie `''` and forces `hasMore = false`; `'friends'` rejects blank cookie and guest HTML with status `401` (and checks mid-session expiry on `page > 1`); `'self'` rejects blank username with `401` and missing user HTML with `404`.
- `[BangumiRepository.ets:fetchChannelPage]` — Falls back to up to 14 public `'subject'` timeline events when `friends` is empty and `fallbackToPublic` is `true` (marking `friendsFromFallback = true`).
- `[BangumiRepository.ets:fetchSubjectReviews]` — Forces `hasMore = items.length > 0 && pager.hasMore && currentPage < totalPages`.
- `[BangumiRepository.ets:fetchCatalogDetail]` — Prefers JSON `/v0/indices/:id` + `/subjects` and falls back to HTML `/index/:id` when JSON fails or returns empty title and subjects.
- `[BangumiRepository.ets:cache_write_behavior]` — Only `fetchYearbook`, `fetchCatalogDetail`, `fetchBlogDetail`, and `fetchGroupDetail` auto-write `ResponseCacheStore` (callers handle cache reads and other keys). Only `fetchTimeline` and `fetchPublicTimeline` propagate HTTP/auth `statusCode`.
- `[BangumiRepository.ets:loadCachedSubjects]` / `loadLocalTracked` — Drop records with `id <= 0` / `subjectId <= 0`; `addOrUpdateLocalTracked` stamps `updatedAt = Date.now()`.

## Side Effects
- `[BangumiRepository.ets:HttpClient]` — Sends outbound JSON HTTP requests to `ApiConstants.API_BASE` and `https://api.anitabi.cn/bangumi/${subjectId}/lite`, and HTML GET requests to `AppSettings.webBaseUrl()`.
- `[BangumiRepository.ets:ResponseCacheStore]` — Writes cached JSON via `setText` (`yearbook_${year}`, `cat_detail_${catalogId}`, `blog_detail_${blogId}`, `group_detail_${groupSlug}`, and arbitrary keys via `saveCachedJson`) and reads via `getText`.
- `[BangumiRepository.ets:PreferencesStore]` — Reads `APP_SETTINGS`, `SEARCH_HISTORY`, `LOCAL_TRACKED`; writes `SEARCH_HISTORY` and `LOCAL_TRACKED`.
- `[AppSettings.ets:AppSettings]` — Mutator methods replace `@Trace` properties/arrays in place to trigger ArkUI V2 observation.
- `[BangumiModels.ets:EpisodeItem.isAired]` — Reads local clock via `new Date()`.

## Verification
- Run in DevEco Studio Local Test (Hypium): `entry/src/test/BangumiUnit.test.ets` (covers `AppSettings`, `WebDavConfig`, and model normalization).
- Build verification: `hvigorw assembleHap`
