# common

[English](./README_en.md)

## 概述
全局只读配置常量、API/路由元数据、HarmonyOS 间距与布局令牌，以及支持 WCAG 2.1 对比度校准的深浅色 `CustomTheme` 调色板工具。

## 接口
- `[Constants.ets:ApiConstants]` — 端点常量（`API_BASE = 'https://api.bgm.tv'`、`WEB_BASE = 'https://bgm.tv'`、`TOKEN_PORTAL_URL = 'https://next.bgm.tv/demo/access-token'`）、构建期注入的版本元数据（`APP_VERSION = BuildProfile.VERSION_NAME`、`APP_VERSION_CODE = BuildProfile.VERSION_CODE`）、User-Agent 字段（`USER_AGENT_DEVELOPER = 'enkansakura'`、`USER_AGENT_APP = 'Bangumi-ark'`、`USER_AGENT_HOMEPAGE = 'https://github.com/EnkanSakura/Bangumi-ark'`、`USER_AGENT`）、默认配置（`DEFAULT_PROXY_HOST = '127.0.0.1'`、`DEFAULT_PROXY_PORT = 7890`、`CONNECT_TIMEOUT_MS = 15000`、`READ_TIMEOUT_MS = 20000`）与 `buildUserAgent(version?)`。
- `[Constants.ets:RouteNames]` — 19 个已注册路由目标常量（`SUBJECT_DETAIL`、`SEARCH`、`TOPIC_DETAIL`、`SETTINGS`、`EPISODE_DETAIL`、`CHARACTER_DETAIL`、`PERSON_DETAIL`、`CHANNEL`、`RANK_LIST`、`NEW_SEASON`、`CATALOG_LIST`、`CATALOG_DETAIL`、`YEARBOOK`、`TAG_BROWSER`、`BLOG_LIST`、`BLOG_DETAIL`、`GROUP_LIST`、`GROUP_DETAIL`、`WEB_LOGIN`）。
- `[Constants.ets:ChannelMeta]` — `ALL_SLUGS = ['anime', 'book', 'game', 'music', 'real']`、`slugToTypeCode(slug)`、`typeCodeToSlug(code)`、`slugToLabel(slug)`、`isValidSlug(slug)`。
- `[Constants.ets:SubjectTypeCode]` — `BOOK = 1`、`ANIME = 2`、`MUSIC = 3`、`GAME = 4`、`REAL = 6`、`label(code)`、`actionVerb(code, collectionType)`。
- `[Constants.ets:CollectionTypeCode]` — `NONE = 0`、`WISH = 1`、`COLLECT = 2`、`DOING = 3`、`ON_HOLD = 4`、`DROPPED = 5`、`label(code)`。
- `[Constants.ets:EpisodeStatusCode]` — `NOT_COLLECTED = 0`、`WISH = 1`、`WATCHED = 2`、`DROPPED = 3`、`label(code)`。
- `[Constants.ets:FilterOption]` — 承载 `key`、`label` 与 `code`（默认 `0`）的数据类。
- `[DesignTokens.ets:DesignTokens]` — 间距（`SPACE_XXS = 2` 至 `SPACE_3XL = 32`、`PAGE_MARGIN_TOP = 36`、`PAGE_MARGIN_BOTTOM = 28`）、圆角（`RADIUS_XS = 6` 至 `RADIUS_PILL = 999`）、字号（`FONT_TITLE_LG = 22` 至 `FONT_MICRO = 11`）、组件尺寸（`TAB_BAR_HEIGHT = 56`、`NAV_BAR_HEIGHT = 48`、`COVER_CARD_W/H`、`COVER_ROW_W/H`）、最大内容宽（`CONTENT_MAX_WIDTH_READ = 760`、`CONTENT_MAX_WIDTH_SETTINGS = 860`、`CONTENT_MAX_WIDTH_GRID = 1040`）以及辅助方法 `pageMargin(breakpoint)`、`tabContentEndOffset(bottomAvoidHeight, hasBottomTabBar?)`、`pageContentEndOffset(bottomAvoidHeight)`。
- `[ThemePalette.ets:ThemeColorPreset]` — 定义单套主题色深浅两套 primary / strong / soft / soft-secondary 的数据类。
- `[ThemePalette.ets:ContrastEvaluation]` — 对比度评估结果接口（`isValid`、`normalizedHex`、`rawOnWhite`、`rawOnDark`、`rawWhiteOnAccent`、`calibratedLightOnWhite`、`calibratedDarkOnDark`、`level`、`summaryText`）。
- `[ThemePalette.ets:ThemePalette]` — `DEFAULT_KEY = 'sakura'`、`CUSTOM_KEY = 'custom'`、`DEFAULT_CUSTOM_HEX = '#7B5CE6'`、`PRESETS`（8 套预设：`sakura`、`sky`、`harmony`、`mint`、`violet`、`amber`、`crimson`、`teal`）、`normalizeHex`、`relativeLuminance`、`contrastRatio`、`buildCustomPreset`、`evaluateContrast`、`resolvePreset`、`isValidKey`、`buildCustomTheme`、`primaryHex`、`strongHex`、`softHex`、`safeColorMetrics`、`primaryColorMetrics`。

## 不变量
- `[Constants.ets:ApiConstants.buildUserAgent]` — `version` 去除空白后若为空则回退至 `APP_VERSION`（`BuildProfile.VERSION_NAME`），输出格式为 `<dev>/<app>/<version> (HarmonyOS) (<homepage>)`。
- `[Constants.ets:ChannelMeta]` — 仅 `anime`、`book`、`game`、`music`、`real` 为合法 slug；未知 slug 或编码默认回退至 `SubjectTypeCode.ANIME`（`2`）/ `'anime'`。
- `[Constants.ets:SubjectTypeCode]` — 数值编码非连续（`1, 2, 3, 4, 6`，无 `5`）；未知 `label()` 返回 `'条目'`；`actionVerb()` 对 `WISH`/`COLLECT`/`DOING` 按 `BOOK -> 读`、`MUSIC -> 听`、`GAME -> 玩`、默认 `-> 看` 映射。
- `[Constants.ets:CollectionTypeCode.label]` / `[Constants.ets:EpisodeStatusCode.label]` — 未知编码分别回退至 `'未收藏'` 与 `'未看'`。
- `[DesignTokens.ets:DesignTokens.pageMargin]` — `'lg' -> 32`、`'md' -> 24`，其余值 `-> 16`。
- `[DesignTokens.ets:DesignTokens.tabContentEndOffset]` — `hasBottomTabBar` 为 `false` 时返回 `max(bottomAvoidHeight, 16) + 16`；否则在 `bottomAvoidHeight <= 0` 时以 `PAGE_MARGIN_BOTTOM`（`28`）替代并加上 `TAB_BAR_HEIGHT`（`56`）+ `SPACE_3XL`（`32`）。
- `[DesignTokens.ets:DesignTokens.pageContentEndOffset]` — 返回 `max(28, bottomAvoidHeight + 8)`。
- `[ThemePalette.ets:ThemePalette.normalizeHex]` — 去空白、转大写、剥离 `#` 与 8 位 `#AARRGGBB` 的前两位透明度、展开 3 位简写为 6 位；仅当 6 位均为合法十六进制字符时返回 `#RRGGBB`，否则返回 `''`。
- `[ThemePalette.ets:ThemePalette.hexToRgb]` / `[ThemePalette.ets:ThemePalette.buildCustomPreset]` — 非法色值回退至 `#7B5CE6`（`(123, 92, 230)`）；`buildCustomPreset` 将 `lightPrimaryL` 限制在 `[0.28, 0.56]`，逐步下调 `lightStrongL` 至与 `#FFFFFF` 对比度 `>= 4.5`（下限 `0.14`），逐步上调 `darkPrimaryL` 至与 `#1D1E20` 对比度 `>= 4.5`（上限 `0.84`），并将 `darkStrong` 亮度设为 `min(0.84, darkPrimaryL + 0.08)`。
- `[ThemePalette.ets:ThemePalette.evaluateContrast]` — `normalizeHex` 长度不为 7 时返回 `'INVALID'`；`rawOnWhite >= 7.0 && rawWhiteOnAccent >= 4.5` 返回 `'AAA'`；`rawOnWhite < 3.0 || rawOnDark < 3.0` 返回 `'WARN'`；其余返回 `'AA'`。
- `[ThemePalette.ets:ThemePalette.resolvePreset]` / `[ThemePalette.ets:ThemePalette.safeColorMetrics]` — 未知预设键回退至 `PRESETS[0]`（`'sakura'`）；`ColorMetrics.resourceColor` 异常时回退至 `ColorMetrics.rgba(240, 145, 153)`。
- `[ThemePalette.ets:BangumiLightColors]` — `BangumiLightColors` 与 `BangumiDarkColors` 均将 `fontEmphasize`/`iconEmphasize`/`interactiveFocus` 映射至 `*Strong`，将 `brand`/`iconSubEmphasize`/`backgroundEmphasize`/`compBackgroundEmphasize`/`interactiveActive` 映射至 `*Primary`，将 `compEmphasizeSecondary` 映射至 `*SoftSecondary`，将 `compEmphasizeTertiary` 映射至 `*Soft`。

## 副作用
- 无

## 验证
- DevEco Studio Local Test（Hypium）：运行 `entry/src/test/BangumiUnit.test.ets`（覆盖 `ApiConstants`、`DesignTokens` 与 `ThemePalette`）。
- 构建验证：`hvigorw assembleHap`
