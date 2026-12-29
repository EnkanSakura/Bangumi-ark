# entryability

[English](./README_en.md)

## 概述
Stage 模型默认 `UIAbility` 入口，负责初始化应用版本元数据、深浅色模式、首选项与文件响应缓存、会话状态恢复、全屏沉浸式窗口布局，以及避让区/窗口尺寸/屏幕变化监听的注册与销毁清理。

## 接口
- `[EntryAbility.ets:EntryAbility]` — 默认导出的 `UIAbility` 子类。
- `[EntryAbility.ets:EntryAbility.onCreate]` — `onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void`
- `[EntryAbility.ets:EntryAbility.onConfigurationUpdate]` — `onConfigurationUpdate(newConfig: Configuration): void`
- `[EntryAbility.ets:EntryAbility.onDestroy]` — `onDestroy(): void`
- `[EntryAbility.ets:EntryAbility.onWindowStageCreate]` — `onWindowStageCreate(windowStage: window.WindowStage): void`
- `[EntryAbility.ets:EntryAbility.onWindowStageDestroy]` — `onWindowStageDestroy(): void`

## 不变量
- `[EntryAbility.ets:onCreate]` — 仅当 `bundleInfo.versionName.length > 0` 时调用 `HttpClient.setUserAgentVersion(bundleInfo.versionName)`。
- `[EntryAbility.ets:onWindowStageCreate]` — 仅当 `windowStage.loadContent('pages/Index', ...)` 返回 falsy `err.code` 时才执行 `setupImmersiveWindow(windowStage)` 与 `AppSessionStore.getInstance().applyDefaultTheme()`。
- `[EntryAbility.ets:setupImmersiveWindow]` — 获取新主窗口并注册 `avoidAreaChange`、`windowSizeChange` 与 `display` `'change'` 监听前，先调用 `cleanupWindowListeners()`。
- `[EntryAbility.ets:setupImmersiveWindow]` — `avoidAreaCallback` 仅在 `AvoidAreaType.TYPE_SYSTEM`、`TYPE_NAVIGATION_INDICATOR` 或 `TYPE_CUTOUT` 时触发 `syncAvoidArea(win)`；`displayChangeCallback` 仅在 `this.mainWindow !== null` 时同步窗口尺寸与避让区。
- `[EntryAbility.ets:syncAvoidArea]` — `topVp` 取 `Math.max(topSysVp, topCutoutVp)`，`bottomVp` 取 `TYPE_NAVIGATION_INDICATOR.bottomRect.height`，`leftVp`/`rightVp` 仅由 `TYPE_CUTOUT` 经 `AppSessionStore.computeCutoutEdgeInsetPx(...)` 计算（仅对 `rightCutoutPx` 传 `isRight = true`）。
- `[EntryAbility.ets:cleanupWindowListeners]` — 仅在目标对象与回调均非空时执行 `off(...)`，随后无条件将 `avoidAreaCallback`、`windowSizeCallback`、`displayChangeCallback` 与 `mainWindow` 置空。
- `[EntryAbility.ets:onDestroy]` / `[EntryAbility.ets:onWindowStageDestroy]` — 两个销毁生命周期钩子均调用 `cleanupWindowListeners()`。

## 副作用
- `[EntryAbility.ets:onCreate]` — 通过 `bundleManager.getBundleInfoForSelfSync(BundleFlag.GET_BUNDLE_INFO_DEFAULT)` 读取包信息并更新 `HttpClient` UA 版本；将应用颜色模式设为 `COLOR_MODE_NOT_SET` 并调用 `AppSessionStore.updateSystemColorMode(...)`；同步初始化 `ResponseCacheStore.init(this.context.filesDir)`；异步启动 `PreferencesStore.init(this.context).then(...)`（未附 `.catch`）以执行 `session.restoreFromStorage()` 与 `session.attachAbility(this.context, this.mainWindow)`。
- `[EntryAbility.ets:onConfigurationUpdate]` — 调用 `AppSessionStore.getInstance().updateSystemColorMode(newConfig.colorMode)`。
- `[EntryAbility.ets:onWindowStageCreate]` — 加载 `'pages/Index'`、配置沉浸式窗口并应用默认主题。
- `[EntryAbility.ets:setupImmersiveWindow]` — 获取 `windowStage.getMainWindowSync()`、绑定至 `AppSessionStore`、开启 `win.setWindowLayoutFullScreen(true)`、同步避让区/窗口尺寸/系统栏颜色，并订阅 `win.on('avoidAreaChange')`、`win.on('windowSizeChange')` 与 `display.on('change')`。
- `[EntryAbility.ets:syncWindowSize]` / `[EntryAbility.ets:syncAvoidArea]` — 读取窗口属性与避让区并换算为 vp，写入 `AppSessionStore`。
- `[EntryAbility.ets:cleanupWindowListeners]` — 在 `try/catch` 内解除窗口与显示监听并清空引用。
- `[EntryAbility.ets:onCreate]` / `[EntryAbility.ets:onDestroy]` — 通过 `hilog`（域名 `0x0B60`，标签 `'BgmEntryAbility'`）输出日志。

## 验证
- 构建验证：`hvigorw assembleHap`
- 运行时验证：在本地 HarmonyOS 模拟器启动 `EntryAbility`，核对全屏布局、挖孔避让与深浅色同步。
