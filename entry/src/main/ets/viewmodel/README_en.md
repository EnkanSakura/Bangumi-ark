# viewmodel

## Overview
ArkUI V2 `@ObservedV2` state layer coordinating global session/theme/responsive-breakpoint state (`AppSessionStore.ets`) and 12 feature ViewModels implementing cache-first hydration, per-section independent loading, request-version stale-response dropping, optimistic episode updates with rollback, and local/cloud progress tracking.

## Interface
- `[AppSessionStore.ets:WindowBreakpoint]` / `[AppSessionStore.ets:WindowHeightBreakpoint]` — `'sm' | 'md' | 'lg'`.
- `[AppSessionStore.ets:AppSessionStore]` — Singleton (`getInstance()`) with `@Trace` auth, user, settings, avoid-area (`top/bottom/left/right`), window/content size and breakpoint fields, `progressVersion`, `settingsVersion`, `barsHidden`, `isSystemDark`, `activeCustomTheme`; static breakpoint/cutout helpers (`resolveWidthBreakpoint`, `resolveHeightBreakpoint`, `computeCutoutEdgeInsetPx`); layout queries (`isWideScreen`, `isLargeScreen`, `isShortHeight`, `isContentWide`, `isContentLarge`, `hasBottomTabBar`, `isSubjectDualPane`, `sheetPreferType`, `sheetDetentOrder`); lifecycle/theme/storage/auth/backup/cache/external-URL actions.
- `[DiscoverViewModel.ets:ChannelFeaturedSectionVM]` / `[DiscoverViewModel.ets:DiscoverViewModel]` — Broadcast calendar (`calendarDays`, `@Computed currentDaySubjects`), ordered channel featured carousels (`syncChannelOrder`, `ensureLoaded`, `refreshAll`, `reloadEnabledChannelsIfNeeded`, `loadCalendar`, `loadAllChannels`, `loadSingleChannel`, `selectWeekday`).
- `[ChannelViewModel.ets:ChannelViewModel]` — Channel aggregation feed (`load(slug, force?)`, `refresh()`).
- `[TimeCapsuleViewModel.ets:CapsuleFeedState]` / `[TimeCapsuleViewModel.ets:TimeCapsuleViewModel]` — 3 scopes (`all`/`friends`/`self`) × 10 categories with paginated `friends`/`self` feeds (`ensureLoaded`, `selectCategory`, `selectCategoryByIndex`, `selectScope`, `onAuthStateChanged`, `refresh`, `loadFeed`, `loadMore`).
- `[ProgressViewModel.ets:ProgressSubjectCardVM]` / `[ProgressViewModel.ets:ProgressFilterState]` / `[ProgressViewModel.ets:ProgressViewModel]` — Cloud (`doing`/`wish`/`on_hold`) and guest local episode tracking (`ensureLoaded`, `refresh`, `selectFilter`, `selectFilterByIndex`, `loadProgress`, `importTodayPopularAnime`, `toggleEpisode`, `watchNextEpisode`, `setEpisodeStatus`, `watchUpToEpisode`, `removeLocalCard`).
- `[RakuenViewModel.ets:RakuenChannelState]` / `[RakuenViewModel.ets:RakuenViewModel]` — 5 Rakuen channel feeds (`all`/`group`/`subject`/`ep`/`mono`) with blocklist and keyword filtering (`visibleTopicsFor`, `ensureLoaded`, `refresh`, `selectChannel`, `selectChannelByIndex`, `updateKeyword`, `loadTopicsFor`).
- `[TimelineViewModel.ets:TimelineFeedState]` / `[TimelineViewModel.ets:TimelineViewModel]` — 5×5 subject-type × status cloud collection matrix plus guest local tracked summary (`ensureLoaded`, `selectMineStatusByIndex`, `selectMineSubjectTypeByIndex`, `refresh`, `refreshLocalSummary`, `loadMineCollections`, `loadFeed`).
- `[SearchViewModel.ets:SearchViewModel]` — Paginated search with history and hot suggestions (`@Computed hasMore`, `init`, `updateKeyword`, `selectType`, `selectSort`, `searchByPreset`, `clearHistory`, `submitSearch`).
- `[SubjectDetailViewModel.ets:SubjectDetailViewModel]` — 9-section concurrent subject loader, rating dispersion (`@Computed ratingStdDev`/`ratingVariance`, `computeStdDev`, `controversyLabel`, `ratingPercent`), paginated reviews and full topics sheets (`openReviewsSheet`, `loadMoreReviews`, `retryReviews`, `openTopicsSheet`), cloud/local collection and episode actions (`toggleLocalTrack`, `saveLocalTrack`, `saveCloudCollection`, `toggleEpisodeWatched`, `setEpisodeStatus`, `watchUpToEpisode`).
- `[CharacterDetailViewModel.ets:CharacterDetailViewModel]` / `[PersonDetailViewModel.ets:PersonDetailViewModel]` — Concurrent 3-part cached loaders (`load`, `toggleSummary`).
- `[EpisodeDetailViewModel.ets:EpisodeDetailViewModel]` / `[TopicDetailViewModel.ets:TopicDetailViewModel]` — Cached discussion loaders (`load`).

## Invariants
- `[AppSessionStore.ets:resolveWidthBreakpoint]` — Width breakpoints: `>= 840vp -> 'lg'`, `>= 600vp -> 'md'`, else `'sm'`. Height breakpoints: `ratio = h/w`, `< 0.8 -> 'sm'`, `< 1.2 -> 'md'`, else `'lg'` (defaults `'lg'` for non-positive dims).
- `[AppSessionStore.ets:layoutQueries]` — `hasBottomTabBar()` is `windowBreakpoint !== 'lg'`; `isSubjectDualPane()` is `contentWidthVp >= 720`; `sheetPreferType(preferSideOnLarge)` yields `BOTTOM` when non-wide, `SIDE` when `preferSideOnLarge && isContentLarge()`, else `CENTER`.
- `[AppSessionStore.ets:computeCutoutEdgeInsetPx]` — Returns `0` when `edgeSizePx <= 0`, accounts for edge offset on leading/trailing edges, and falls back to `edgeSizePx` if computed extent exceeds `axisSizePx / 3`.
- `[AppSessionStore.ets:syncSystemBarColor]` — No-ops when `mainWindow === null` or `deviceInfo.deviceType === '2in1'`.
- `[AppSessionStore.ets:clearAllPersonalData]` — Clears auth, cookie, local tracked, search history, image cache, and API count, but intentionally does **not** call `ResponseCacheStore.clearAll()` (unlike `clearApiJsonCache` / `clearAllCaches`).
- `[DiscoverViewModel.ets:loadAllChannels]` / `[SubjectDetailViewModel.ets:load]` — Hydrate cache immediately, preserve existing items on error/empty responses, and gate background refreshes via `ImmersiveHelper.shouldSkipBackgroundRefresh`.
- `[SubjectDetailViewModel.ets:loadSeq]` / `[ProgressViewModel.ets:loadCloudProgress]` / `[RakuenViewModel.ets:loadTopicsFor]` / `[TimeCapsuleViewModel.ets:loadFeed]` / `[TimelineViewModel.ets:loadFeed]` — Increment per-key/per-load sequence counters to drop stale async completions; `Progress` and `SubjectDetail` episode mutations guard re-entry via `card.isSyncing`, apply optimistic updates, and roll back on cloud failure (`SubjectDetail` also promotes `NONE -> DOING` before cloud episode updates).
- `[TimeCapsuleViewModel.ets:loadMore]` — Scope `'all'` never paginates (`hasMore` forced `false`); `'friends'` requires `hasWebCookie`, `'self'` requires `currentUser.username`; ID deduplication merges pages.
- `[SearchViewModel.ets:submitSearch]` — Fixed `pageSize = 20`, history deduplicated and capped at 10 items.
- `[TimelineViewModel.ets:feedStates]` — Fixed 5×5 flattened matrix; out-of-range indices clamp to `0`; reloads when `progressVersion` or logged-in username changes.
- `[CharacterDetailViewModel.ets:load]` / `[PersonDetailViewModel.ets:load]` / `[SubjectDetailViewModel.ets:load]` — Execute independent section requests concurrently via `Promise.all` so one failing API never blocks other sections.

## Side Effects
- `[AppSessionStore.ets:AppSessionStore]` — Reads/writes/removes all 11 `PrefKeys` in `PreferencesStore`; calls `HttpClient.setTimeouts`, `ThemeControl.setDefaultTheme`, `setColorMode`, `setWindowSystemBarProperties`, `abilityContext.startAbility` (external browser), `ProxyImageLoader.clearCache()`, `ResponseCacheStore.clearAll()`, and `BangumiRepository.fetchMe`; bumps `progressVersion` / `settingsVersion`.
- Feature ViewModels — Read/write feature-specific JSON keys in `ResponseCacheStore` via `BangumiRepository.loadCachedJson`/`saveCachedJson`, check cache ages via `ResponseCacheStore.getEntryAgeMinutes`, issue Bangumi/Anitabi network calls via `BangumiRepository`, mutate `PrefKeys.LOCAL_TRACKED` and `PrefKeys.SEARCH_HISTORY`, and call `AppSessionStore.setBarsHidden(false)` / `notifyProgressChanged()`.

## Verification
- Run in DevEco Studio Local Test (Hypium): `entry/src/test/BangumiUnit.test.ets` (covers `AppSessionStore` breakpoints, cutout math, sheet prefer type, and `SubjectDetailViewModel` rating dispersion).
- Build verification: `hvigorw assembleHap`
