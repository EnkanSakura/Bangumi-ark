# entryability

## Overview
Default Stage-model `UIAbility` entry point that initializes bundle version metadata, color mode, preferences and file response caches, session restoration, full-screen immersive window layout, and avoid-area/size/display listeners with teardown cleanup.

## Interface
- `[EntryAbility.ets:EntryAbility]` — Default exported class extending `UIAbility`.
- `[EntryAbility.ets:EntryAbility.onCreate]` — `onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void`
- `[EntryAbility.ets:EntryAbility.onConfigurationUpdate]` — `onConfigurationUpdate(newConfig: Configuration): void`
- `[EntryAbility.ets:EntryAbility.onDestroy]` — `onDestroy(): void`
- `[EntryAbility.ets:EntryAbility.onWindowStageCreate]` — `onWindowStageCreate(windowStage: window.WindowStage): void`
- `[EntryAbility.ets:EntryAbility.onWindowStageDestroy]` — `onWindowStageDestroy(): void`

## Invariants
- `[EntryAbility.ets:onCreate]` — Calls `HttpClient.setUserAgentVersion(bundleInfo.versionName)` only when `bundleInfo.versionName.length > 0`.
- `[EntryAbility.ets:onWindowStageCreate]` — Calls `setupImmersiveWindow(windowStage)` and `AppSessionStore.getInstance().applyDefaultTheme()` only when `windowStage.loadContent('pages/Index', ...)` succeeds with falsy `err.code`.
- `[EntryAbility.ets:setupImmersiveWindow]` — Calls `cleanupWindowListeners()` before acquiring the main window and attaching `avoidAreaChange`, `windowSizeChange`, and `display` `'change'` listeners.
- `[EntryAbility.ets:setupImmersiveWindow]` — `avoidAreaCallback` triggers `syncAvoidArea(win)` only for `AvoidAreaType.TYPE_SYSTEM`, `TYPE_NAVIGATION_INDICATOR`, or `TYPE_CUTOUT`; `displayChangeCallback` syncs size and avoid areas only when `this.mainWindow !== null`.
- `[EntryAbility.ets:syncAvoidArea]` — Computes `topVp` as `Math.max(topSysVp, topCutoutVp)`, `bottomVp` from `TYPE_NAVIGATION_INDICATOR.bottomRect.height`, and `leftVp`/`rightVp` solely from `TYPE_CUTOUT` via `AppSessionStore.computeCutoutEdgeInsetPx(...)` (`isRight = true` only for `rightCutoutPx`).
- `[EntryAbility.ets:cleanupWindowListeners]` — Detaches listeners only when both target and callback are non-null, then unconditionally nulls `avoidAreaCallback`, `windowSizeCallback`, `displayChangeCallback`, and `mainWindow`.
- `[EntryAbility.ets:onDestroy]` / `[EntryAbility.ets:onWindowStageDestroy]` — Both lifecycle teardown hooks call `cleanupWindowListeners()`.

## Side Effects
- `[EntryAbility.ets:onCreate]` — Reads bundle info via `bundleManager.getBundleInfoForSelfSync(BundleFlag.GET_BUNDLE_INFO_DEFAULT)`, mutates `HttpClient` UA version, sets application color mode to `COLOR_MODE_NOT_SET`, updates `AppSessionStore.updateSystemColorMode(...)`, synchronously initializes `ResponseCacheStore.init(this.context.filesDir)`, and starts async `PreferencesStore.init(this.context).then(...)` (without a `.catch` handler) to call `session.restoreFromStorage()` and `session.attachAbility(this.context, this.mainWindow)`.
- `[EntryAbility.ets:onConfigurationUpdate]` — Updates `AppSessionStore.getInstance().updateSystemColorMode(newConfig.colorMode)`.
- `[EntryAbility.ets:onWindowStageCreate]` — Loads `'pages/Index'` via `windowStage.loadContent`, calls `setupImmersiveWindow`, and applies the default theme.
- `[EntryAbility.ets:setupImmersiveWindow]` — Acquires `windowStage.getMainWindowSync()`, attaches it to `AppSessionStore`, enables `win.setWindowLayoutFullScreen(true)`, syncs avoid areas/window size/system bar colors, and subscribes to `win.on('avoidAreaChange')`, `win.on('windowSizeChange')`, and `display.on('change')`.
- `[EntryAbility.ets:syncWindowSize]` / `[EntryAbility.ets:syncAvoidArea]` — Queries window properties/avoid areas, converts px to vp, and mutates `AppSessionStore` dimensions and safe-area insets.
- `[EntryAbility.ets:cleanupWindowListeners]` — Calls `off(...)` on `mainWindow` and `display` (wrapped in try/catch) and clears references.
- `[EntryAbility.ets:onCreate]` / `[EntryAbility.ets:onDestroy]` — Emits `hilog` entries under domain `0x0B60`, tag `'BgmEntryAbility'`.

## Verification
- Build verification: `hvigorw assembleHap`
- Runtime verification: launch `EntryAbility` on a local HarmonyOS emulator and confirm full-screen layout, cutout avoidance, and color mode sync.
