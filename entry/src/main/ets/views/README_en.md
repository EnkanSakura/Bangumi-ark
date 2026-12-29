# views

## Overview
Five primary tab views rendered inside `pages/Index.ets`: Discover (broadcast calendar, configurable basic function grid, and channel carousels), Time Capsule (scoped and categorized timeline event `Swiper`), Progress (cloud `Swiper` or guest local episode tracking cards), Rakuen (multi-channel community topic `Swiper`), and Timeline/Mine (profile banner, cloud collection `Swiper`, or local tracked archive).

## Interface
- `[DiscoverTabView.ets:BasicNavEntry]` / `[DiscoverTabView.ets:BASIC_NAV_CATALOG]` — 10 configurable basic navigation entries (`rank`, `new_season`, `catalog`, `yearbook`, `tags`, `blog`, `group`, `search`, `rakuen`, `timeline`).
- `[DiscoverTabView.ets:DiscoverTabView]` — `@ComponentV2` with `@Param vm: DiscoverViewModel`, `scroller`, `topContentOffset`; `@Event onOpenSubject`, `onOpenSearch` (declared, currently unused), `onOpenChannel`, `onOpenBasicFunction`.
- `[TimeCapsuleTabView.ets:TimeCapsuleTabView]` — `@ComponentV2` with `@Param vm: TimeCapsuleViewModel`, `scrollers`, `topContentOffset`; `@Event onOpenTarget`, `onOpenLogin`, `onOpenSettings`.
- `[TimeCapsuleTabView.ets:buildSubjectStubFromTarget]` — Exported helper converting a `TimelineTargetItem` to a `SubjectItem` stub.
- `[ProgressTabView.ets:ProgressTabView]` — `@ComponentV2` with `@Param vm: ProgressViewModel`, `scrollers`, `topContentOffset`; `@Event onOpenSubject`, `onOpenEpisodeDiscussion`; hosts episode action `.bindSheet`.
- `[RakuenTabView.ets:RakuenTabView]` — `@ComponentV2` with `@Param vm: RakuenViewModel`, `scrollers`, `topContentOffset`; `@Event onOpenTopic`.
- `[TimelineTabView.ets:TimelineTabView]` — `@ComponentV2` with `@Param vm: TimelineViewModel`, `scrollers`, `topContentOffset`; `@Event onOpenSubject`, `onOpenSettings`.
- Subdirectory components: [components](./components/README_en.md) — Shared auth sheet, proxy images, native chip/segment/refresh/episode widgets, layered icon, subject cards, and detail reader sheets.

## Invariants
- `[DiscoverTabView.ets:navColumnsCount]` — Renders a single row of `activeCount` columns when `isContentLarge() || (isLargeScreen() && contentWidthVp >= 680)`, otherwise 4 or 5 per `discoverBasicNavColumns`; auto-scrolls selected weekday into view at most once per mount (`hasAutoScrolledWeekday`); caps channel items with `resolveFeaturedCount(contentBreakpoint)`.
- `[TimeCapsuleTabView.ets:CapsuleCategoryPage]` — Scope `'friends'` gates on `hasWebCookie`, `'self'` gates on `currentUser.username`; `onReachEnd` triggers `vm.loadMore` only when `hasMore`, idle, `!needsLogin`, and no `loadMoreError`; `resolveEventTargets` falls back across target kinds in fixed precedence (blog → topic → person → character → catalog → group → subject → relation).
- `[ProgressTabView.ets:ProgressTabView]` — Renders multi-filter cloud `Swiper` only when `isLoggedIn && currentUser.username.length > 0`, else single guest local page; caps inline episode cells at 24 per card (`+N 全部` opens detail); uses 2 lanes when `hasCards() && isContentWide()`; snapshots `activeCard`/`activeEpisode` and dismisses sheet before invoking async actions.
- `[RakuenTabView.ets:RakuenChannelPage]` — Topic badges highlight when `replyCount >= 20`; uses 2 lanes when `hasVisibleTopics() && isContentWide()`; ignores `onDidScroll` from non-active `Swiper` pages.
- `[TimelineTabView.ets:TimelineTabView]` — Uses compact profile header when `isShortHeight() || isContentWide()`; stacks filter controls when `contentWidthVp < 360` (or `< 390` in `'comfortable'` density); caps segment width at `520vp` when `>= 720vp`; logged-in `Swiper` and local archive `List` switch to 2 lanes when `isContentWide()`.
- All scrollable tab pages ignore `onDidScroll` when not the active `Swiper` index and feed `ScrollHideDetector` into `session.setBarsHidden(hidden)` so bars auto-hide smoothly on upward scrolls.

## Side Effects
- Lifecycle hooks (`aboutToAppear`) call `vm.ensureLoaded()` and sync `Swiper` indices; `@Monitor` handlers call `swiperController.changeIndex(targetIdx, true)` when indices change externally.
- Pull-to-refresh, retry, pagination (`onReachEnd`), weekday/filter/search controls, and episode tap/long-press gestures call ViewModel network/cache/persistence methods, trigger haptics, and show `promptAction` toasts.
- Scroll callbacks mutate `AppSessionStore.barsHidden` via `ScrollHideDetector`; card/row/topic/nav taps emit `@Event` callbacks to `pages/Index.ets` for navigation.

## Verification
- Build verification: `hvigorw assembleHap`
- Static & runtime verification: `trap_scan.mjs`, CodeLinter, and emulator tab-switch/scroll-hide/swipe checks.
