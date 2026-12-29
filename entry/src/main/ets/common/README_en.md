# common

## Overview
Shared read-only configuration constants, API/route metadata, HarmonyOS spacing and layout tokens, and light/dark `CustomTheme` palette utilities with WCAG 2.1 contrast calibration.

## Interface
- `[Constants.ets:ApiConstants]` — Endpoint constants (`API_BASE = 'https://api.bgm.tv'`, `WEB_BASE = 'https://bgm.tv'`, `TOKEN_PORTAL_URL = 'https://next.bgm.tv/demo/access-token'`), build-sourced version metadata (`APP_VERSION = BuildProfile.VERSION_NAME`, `APP_VERSION_CODE = BuildProfile.VERSION_CODE`), User-Agent fields (`USER_AGENT_DEVELOPER = 'enkansakura'`, `USER_AGENT_APP = 'Bangumi-ark'`, `USER_AGENT_HOMEPAGE = 'https://github.com/EnkanSakura/Bangumi-ark'`, `USER_AGENT`), defaults (`DEFAULT_PROXY_HOST = '127.0.0.1'`, `DEFAULT_PROXY_PORT = 7890`, `CONNECT_TIMEOUT_MS = 15000`, `READ_TIMEOUT_MS = 20000`), and `buildUserAgent(version?)`.
- `[Constants.ets:RouteNames]` — 19 registered destination name constants (`SUBJECT_DETAIL`, `SEARCH`, `TOPIC_DETAIL`, `SETTINGS`, `EPISODE_DETAIL`, `CHARACTER_DETAIL`, `PERSON_DETAIL`, `CHANNEL`, `RANK_LIST`, `NEW_SEASON`, `CATALOG_LIST`, `CATALOG_DETAIL`, `YEARBOOK`, `TAG_BROWSER`, `BLOG_LIST`, `BLOG_DETAIL`, `GROUP_LIST`, `GROUP_DETAIL`, `WEB_LOGIN`).
- `[Constants.ets:ChannelMeta]` — `ALL_SLUGS = ['anime', 'book', 'game', 'music', 'real']`, `slugToTypeCode(slug)`, `typeCodeToSlug(code)`, `slugToLabel(slug)`, `isValidSlug(slug)`.
- `[Constants.ets:SubjectTypeCode]` — `BOOK = 1`, `ANIME = 2`, `MUSIC = 3`, `GAME = 4`, `REAL = 6`, `label(code)`, `actionVerb(code, collectionType)`.
- `[Constants.ets:CollectionTypeCode]` — `NONE = 0`, `WISH = 1`, `COLLECT = 2`, `DOING = 3`, `ON_HOLD = 4`, `DROPPED = 5`, `label(code)`.
- `[Constants.ets:EpisodeStatusCode]` — `NOT_COLLECTED = 0`, `WISH = 1`, `WATCHED = 2`, `DROPPED = 3`, `label(code)`.
- `[Constants.ets:FilterOption]` — Class holding `key`, `label`, and `code` (default `0`).
- `[DesignTokens.ets:DesignTokens]` — Spacing (`SPACE_XXS = 2` through `SPACE_3XL = 32`, `PAGE_MARGIN_TOP = 36`, `PAGE_MARGIN_BOTTOM = 28`), radius (`RADIUS_XS = 6` through `RADIUS_PILL = 999`), typography (`FONT_TITLE_LG = 22` through `FONT_MICRO = 11`), component sizes (`TAB_BAR_HEIGHT = 56`, `NAV_BAR_HEIGHT = 48`, `COVER_CARD_W/H`, `COVER_ROW_W/H`), max widths (`CONTENT_MAX_WIDTH_READ = 760`, `CONTENT_MAX_WIDTH_SETTINGS = 860`, `CONTENT_MAX_WIDTH_GRID = 1040`), and helpers `pageMargin(breakpoint)`, `tabContentEndOffset(bottomAvoidHeight, hasBottomTabBar?)`, `pageContentEndOffset(bottomAvoidHeight)`.
- `[ThemePalette.ets:ThemeColorPreset]` — Data class defining light/dark primary, strong, soft, and soft-secondary colors for a theme preset.
- `[ThemePalette.ets:ContrastEvaluation]` — Contrast evaluation result interface (`isValid`, `normalizedHex`, `rawOnWhite`, `rawOnDark`, `rawWhiteOnAccent`, `calibratedLightOnWhite`, `calibratedDarkOnDark`, `level`, `summaryText`).
- `[ThemePalette.ets:ThemePalette]` — `DEFAULT_KEY = 'sakura'`, `CUSTOM_KEY = 'custom'`, `DEFAULT_CUSTOM_HEX = '#7B5CE6'`, `PRESETS` (8 presets: `sakura`, `sky`, `harmony`, `mint`, `violet`, `amber`, `crimson`, `teal`), `normalizeHex`, `relativeLuminance`, `contrastRatio`, `buildCustomPreset`, `evaluateContrast`, `resolvePreset`, `isValidKey`, `buildCustomTheme`, `primaryHex`, `strongHex`, `softHex`, `safeColorMetrics`, `primaryColorMetrics`.

## Invariants
- `[Constants.ets:ApiConstants.buildUserAgent]` — Trims `version` and falls back to `APP_VERSION` (`BuildProfile.VERSION_NAME`) when empty; formats as `<dev>/<app>/<version> (HarmonyOS) (<homepage>)`.
- `[Constants.ets:ChannelMeta]` — Only `anime`, `book`, `game`, `music`, and `real` are valid slugs; unknown slugs or codes default to `SubjectTypeCode.ANIME` (`2`) / `'anime'`.
- `[Constants.ets:SubjectTypeCode]` — Numeric codes are non-contiguous (`1, 2, 3, 4, 6`; no `5`); unknown `label()` returns `'条目'`. `actionVerb()` uses `BOOK -> 读`, `MUSIC -> 听`, `GAME -> 玩`, default `-> 看` for `WISH`/`COLLECT`/`DOING`.
- `[Constants.ets:CollectionTypeCode.label]` / `[Constants.ets:EpisodeStatusCode.label]` — Unknown codes fall back to `'未收藏'` and `'未看'` respectively.
- `[DesignTokens.ets:DesignTokens.pageMargin]` — Maps `'lg' -> 32`, `'md' -> 24`, and all other values `-> 16`.
- `[DesignTokens.ets:DesignTokens.tabContentEndOffset]` — When `hasBottomTabBar` is `false`, returns `max(bottomAvoidHeight, 16) + 16`; otherwise substitutes `PAGE_MARGIN_BOTTOM` (`28`) when `bottomAvoidHeight <= 0` and adds `TAB_BAR_HEIGHT` (`56`) + `SPACE_3XL` (`32`).
- `[DesignTokens.ets:DesignTokens.pageContentEndOffset]` — Returns `max(28, bottomAvoidHeight + 8)`.
- `[ThemePalette.ets:ThemePalette.normalizeHex]` — Trims, uppercases, strips `#`, strips leading 2-char alpha from 8-char `#AARRGGBB`, expands 3-char shorthand to 6 chars, and returns `#RRGGBB` only when all 6 chars are valid hex digits; otherwise returns `''`.
- `[ThemePalette.ets:ThemePalette.hexToRgb]` / `[ThemePalette.ets:ThemePalette.buildCustomPreset]` — Invalid hex falls back to `#7B5CE6` (`(123, 92, 230)`); `buildCustomPreset` clamps `lightPrimaryL` to `[0.28, 0.56]`, steps `lightStrongL` down until contrast vs `#FFFFFF` reaches `>= 4.5` (floor `0.14`), steps `darkPrimaryL` up until contrast vs `#1D1E20` reaches `>= 4.5` (cap `0.84`), and sets `darkStrong` lightness to `min(0.84, darkPrimaryL + 0.08)`.
- `[ThemePalette.ets:ThemePalette.evaluateContrast]` — Returns `'INVALID'` if `normalizeHex` length !== 7, `'AAA'` if `rawOnWhite >= 7.0 && rawWhiteOnAccent >= 4.5`, `'WARN'` if `rawOnWhite < 3.0 || rawOnDark < 3.0`, else `'AA'`.
- `[ThemePalette.ets:ThemePalette.resolvePreset]` / `[ThemePalette.ets:ThemePalette.safeColorMetrics]` — Unknown preset keys fall back to `PRESETS[0]` (`'sakura'`); `ColorMetrics.resourceColor` errors fall back to `ColorMetrics.rgba(240, 145, 153)`.
- `[ThemePalette.ets:BangumiLightColors]` — Both `BangumiLightColors` and `BangumiDarkColors` map `fontEmphasize`/`iconEmphasize`/`interactiveFocus` to `*Strong`, `brand`/`iconSubEmphasize`/`backgroundEmphasize`/`compBackgroundEmphasize`/`interactiveActive` to `*Primary`, `compEmphasizeSecondary` to `*SoftSecondary`, and `compEmphasizeTertiary` to `*Soft`.

## Side Effects
- None

## Verification
- Run in DevEco Studio Local Test (Hypium): `entry/src/test/BangumiUnit.test.ets` (covers `ApiConstants`, `DesignTokens`, and `ThemePalette`).
- Build verification: `hvigorw assembleHap`
