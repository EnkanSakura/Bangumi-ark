# components

## Overview
Reusable ArkUI V2 UI widgets shared across main tabs, detail pages, and modals: Bangumi token auth sheet, proxy-aware network image loader, official `@kit.UIDesignKit` chip/segment wrappers, immersive pull-to-refresh overlay, score/episode/state widgets, layered app icon, subject poster and ranking cards, and cached blog/topic detail reader sheets.

## Interface
- `[AuthSheet.ets:AuthSheetContent]` — `@ComponentV2` with `@Event onClose`, `@Event onAuthChanged(message)`.
- `[BgmNetworkImage.ets:BgmNetworkImage]` — `@ComponentV2` with `@Param imgUrl`, `imgWidth` (`64`), `imgHeight` (`64`), `imgRadius` (`8`), `fallbackIcon`, `fallbackIconSize` (`20`).
- `[CommonComponents.ets:BgmNativeChipBar]` — Wraps `ChipGroupV2` (`@Param labels`, `selectedIndex`, `inTitleBar`, `horizontalSpace`, `verticalPadding`, `@Event onSelectIndex`).
- `[CommonComponents.ets:BgmNativeSegmentControl]` — Wraps `CapsuleSegmentButtonV2` (`@Param labels`, `selectedIndex`, `@Event onSelectIndex`).
- `[CommonComponents.ets:BgmImmersiveRefresh]` — Wraps `Refresh` with an offset loading overlay (`@Param refreshing`, `topOffset`, `@Event onRefresh`, `@BuilderParam content`).
- `[CommonComponents.ets:BgmScoreBadge]` — `@ComponentV2` (`@Param score`, `rank`, `compact`).
- `[CommonComponents.ets:BgmEpisodeGridCell]` — `@ComponentV2` (`@Param episode`, `@Event onTapEpisode`, `@Event onLongPressEpisode`).
- `[CommonComponents.ets:BgmEpisodeActionSheetContent]` — `@ComponentV2` (`@Param episode`, `subjectTitle`, `showDiscussionAction`, `@Event onSelectStatus`, `onWatchUpTo`, `onOpenDiscussion`, `onClose`).
- `[CommonComponents.ets:BgmLoadingView]` / `BgmSectionLoading` / `BgmErrorView` / `BgmEmptyView` — Full-page and section state placeholders.
- `[CommonComponents.ets:BgmAppIcon]` — `@ComponentV2` (`@Param iconSize = 48`, `iconRadius = 14`) stacking `app.media.background` and `app.media.foreground`.
- `[SubjectCard.ets:SubjectPosterCard]` — `@ComponentV2` (`@Param subject`, `cardIdPrefix = 'cal'`, `@Event onTapSubject(subject, cardId)`).
- `[SubjectCard.ets:SubjectRankRow]` — `@ComponentV2` (`@Param subject`, `displayOrder = 0`, `cardIdPrefix = 'rank'`, `@Event onTapSubject(subject, cardId)`).
- `[SubjectDetailSheets.ets:SubjectBlogSheetContent]` — `@ComponentV2` (`@Param blogId`, `titleHint`, `authorHint`).
- `[SubjectDetailSheets.ets:SubjectTopicSheetContent]` — `@ComponentV2` (`@Param topicId`, `topicType = 'subject'`, `titleHint`, `sourceHint`, `webUrl`).

## Invariants
- `[AuthSheet.ets:AuthSheetContent]` — Token `TextInput` uses `InputType.Password`; submit button is enabled only when `!isSubmitting && tokenInput.trim().length > 0`; clears input and invokes `onAuthChanged`/`onClose` only when `loginWithToken` returns an empty error string.
- `[BgmNetworkImage.ets:syncImage]` — Activates `ProxyImageLoader` `PixelMap` path only when `imgUrl` is non-empty and `HttpClient.isCustomProxyActive()` is `true`; guards async assignment with `this.imgUrl === targetUrl && pm !== null`.
- `[CommonComponents.ets:BgmNativeChipBar]` / `BgmNativeSegmentControl` — `ChipGroupV2` renders when `chipItems.length > 0` (single-select, applies `buildTitleBarControlMaterial` only when `inTitleBar` is `true`, rebuilds styles via `@Monitor` on theme/material changes); `CapsuleSegmentButtonV2` renders only when `segmentItems.length >= 2`.
- `[CommonComponents.ets:BgmImmersiveRefresh]` — Uses `refreshOffset(64)`, `pullDownRatio(0.68)`, `HitTestMode.None` overlay shifted by `topOffset`, and fades indicator opacity to `0` for `pullOffset <= 10` (`1` while refreshing).
- `[CommonComponents.ets:BgmEpisodeGridCell]` — Renders `WATCHED`/`WISH`/`DROPPED`/`NOT_COLLECTED` and aired states; applies `LineThrough` decoration when `DROPPED`.
- `[CommonComponents.ets:BgmAppIcon]` — Reuses `$r('app.media.background')` beneath `$r('app.media.foreground')` inside a clipped `Stack` (zero duplicate icon assets).
- `[SubjectCard.ets:SubjectPosterCard]` / `SubjectRankRow` — Element IDs `${cardIdPrefix}_${subject.id}` enable long-take transition capture; `SubjectPosterCard` prefers `doingCount` over `airDate` when `> 0`; `SubjectRankRow` renders top-left rank badge only for `1 <= displayOrder <= 3`.
- `[SubjectDetailSheets.ets:SubjectBlogSheetContent]` / `SubjectTopicSheetContent` — Guard async results with `loadSeq`, hydrate cache first (`blog_detail_${id}` / `topic_detail_${topicType}_${id}`), skip background refresh via `shouldSkipBackgroundRefresh`, and surface errors only when rendered content is empty. (Note: `SubjectTopicSheetContent`'s `@Monitor` observes `topicId`, not `topicType`.)

## Side Effects
- `[AuthSheet.ets:handleBindToken]` / `handleLogout` — Call `AppSessionStore.loginWithToken` / `logout`, then emit `onAuthChanged` and `onClose`.
- `[BgmNetworkImage.ets:syncImage]` — Reads `ProxyImageLoader.getCached` and triggers async `ProxyImageLoader.load`.
- `[CommonComponents.ets:BgmEpisodeGridCell]` — Triggers light haptic feedback, spring press scale animation (`setTimeout(..., 120)`), and 380ms `LongPressGesture`.
- `[SubjectDetailSheets.ets:SubjectBlogSheetContent]` / `SubjectTopicSheetContent` — Read/write `BangumiRepository` cache, read `ResponseCacheStore.getEntryAgeMinutes`, and fetch `fetchBlogDetail` / `fetchTopicDetail`.
- Interactive components emit `@Event` callbacks to parent views/pages.

## Verification
- Build verification: `hvigorw assembleHap`
- Static check: DevEco CodeLinter and `trap_scan.mjs` (local `.agents/skills/hmos-arkui-develop-skill/scripts/trap_scan.mjs`).
