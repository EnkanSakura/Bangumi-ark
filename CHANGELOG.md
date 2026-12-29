# CHANGELOG.md — 未提交累计净变更

- **基准提交（HEAD）**：`80e388d`（`feat: add dual subject sheets, expand time capsule, and enable tab swiping`）
- **合并规则**：按 `AGENTS.md` 第 9 条，每轮结束依据 `ROUND_CHANGE.md` 合并更新，去除重复修改与已被后续方案覆盖的中间状态。

## 多设备响应式基建、避让区与转场稳定性
- **窗口/内容区双维度断点与挖孔避让（`AppSessionStore.ets`、`EntryAbility.ets`）**：新增 `WindowBreakpoint` / `WindowHeightBreakpoint`、`windowHeightVp`、`heightBreakpoint`、`leftAvoidWidth`、`rightAvoidWidth`、`contentWidthVp`、`contentBreakpoint` 及助手方法（`isShortHeight()`、`isContentWide()`、`isContentLarge()`、`hasBottomTabBar()`、`isSubjectDualPane()`、`sheetPreferType(preferSideOnLarge)`、`syncContentWidth`、`updateWindowSize`、`updateAvoidAreas`）；`EntryAbility` 增补 `AvoidAreaType.TYPE_CUTOUT` 与 `display.on('change')` 监听，并在 `onWindowStageDestroy()` / `onDestroy()` 幂等清理防泄漏。
- **间距与限宽规范（`DesignTokens.ets`）**：新增 `CONTENT_MAX_WIDTH_READ = 760`、`CONTENT_MAX_WIDTH_SETTINGS = 860`、`CONTENT_MAX_WIDTH_GRID = 1040`；`tabContentEndOffset(bottomAvoidHeight, hasBottomTabBar = true)` 在 `lg` 侧栏无底栏态下自动回收约 `88vp` 底部冗余留白。
- **沉浸材质与日志清洁（`ImmersiveHelper.ets`）**：新增 API 15+ `buildSheetRadius(radiusVp = 24): LengthMetrics`；`buildTitleBarStyle` 移除冗余显式 `blurEffectiveStartOffset`/`blurEffectiveEndOffset` 消除 `HDS_NAV: ParseScrollEffect` 报错，完整保留 `ScrollEffectType.IMMERSIVE_GRADIENT_BLUR` 与 `hdsMaterial.MaterialType.IMMERSIVE`。
- **一镜到底转场防重与跨折叠守护（`LongTakeTransition.ets`）**：收紧 `timeout` 与兜底定时器层级，在 `safeDone()` 与 `onTransitionEnd` 中统一清理定时器并做幂等保护，彻底消除 `AceNavigation` 重复结束动画错误；`CardRectSnapshot` 记录窗口尺寸并在折叠/展开/旋转（视口变化 `>=48vp`）后自动跳过过时坐标 POP 动画。

## 导航框架、标题栏恢复与共享组件
- **D1=A 自适应主导航与沉浸可滚侧边栏（`Index.ets`）**：`sm`/`md`（`<840vp`）统一保留底部悬浮光感 `HdsTabs`，仅 `lg`（`>=840vp`）在根页签（`navStackDepth === 0`）展示 `uiMaterial.ImmersiveMaterial` 可滚动 `SideRail`（遵循顶部/底部/左侧挖孔避让），push 任意二级页自动隐藏侧边栏并通过 `navStack.setInterception` + `onNavBarStateChange` 三重同步防止栈深漂移；`HdsNavigation.onAreaChange` 实时同步 `contentWidthVp` 与 `contentBreakpoint` 使标题栏与正文边距完全对齐。
- **P0-1 标题栏消失根治与 P1-4 时光机顶部空洞修复（`Index.ets`）**：新增 `resetTitleBarAndBars()` 在切 Tab、窗口断点变化及返回根页时复位 `HdsNavigation` 滚动隐藏态与底栏显隐；Tab 4（`时光机`）禁用 `dynamicHideTitleBar` 避免固定头卡上方产生空白空洞。
- **共享刷新居中与单集弹窗适配（`CommonComponents.ets`）**：`BgmNativeChipBar` 切至 `contentBreakpoint`；`BgmImmersiveRefresh` 保持签名兼容并内建水平居中包装器；`BgmEpisodeActionSheetContent` 增加 `Scroll` 防矮屏裁切、元信息行改用 `FlexWrap.Wrap` 适配 `362vp` 窄屏。

## 主 Tab、条目详情、设置与二级页多端适配
- **五大主 Tab（`DiscoverTabView`、`TimeCapsuleTabView`、`ProgressTabView`、`RakuenTabView`、`TimelineTabView`）**：全部切换 `contentBreakpoint` 与 `hasBottomTabBar()`；`Discover` `lg` 基本功能入口单行铺满；`TimeCapsule`/`Progress`/`Rakuen`/`Timeline` 宽屏启用居中双栏（`1040vp`）并隔离全宽头尾与空/加载态；`Timeline` 矮屏/宽屏采用紧凑单行头卡并优化 `362vp` 筛选栏零裁切；`Progress` 补齐单集 `.bindSheet` `preferType`/`radius` 与换行图例。
- **条目详情页（`SubjectDetailPage.ets`）**：双栏阈值提升至 `contentWidthVp >= 720`（`38%` / `320–420vp` 左栏、`16vp` 紧凑边距、双 `Scroller` 同步绑定，`<720vp` 居中限宽 `760vp`）；收藏半模态包裹 `Scroll`；全部 4 处 `.bindSheet` 接入 D3=B `preferType` 与显式圆角，其中 `lg` 列表与阅读抽屉启用 `440vp` `SheetType.SIDE` 并配避让状态栏电量图标及右侧挖孔的自定义顶栏（浅色/深色 `0` 重叠）。
- **设置页（`SettingsPage.ets`）**：`860vp` 内容居中展示，主题色对比度徽章行改 `FlexWrap.Wrap`，分类半模态补齐 `$$`、`preferType` 与显式圆角。
- **16 个二级浏览与阅读页**：11 个列表/网格页（`SearchPage`、`ChannelPage`、`RankListPage`、`NewSeasonPage`、`TagBrowserPage`、`CatalogDetailPage`、`CatalogListPage`、`BlogListPage`、`GroupDetailPage`、`GroupListPage`、`YearbookPage`）升级宽屏居中双栏（`1040vp`）并修复 `CatalogDetail` 头卡与 `RankList` 页脚落入单栏问题、精简窄屏搜索占位符；5 个阅读/详情页（`BlogDetailPage`、`TopicDetailPage`、`EpisodeDetailPage`、`CharacterDetailPage`、`PersonDetailPage`）居中限宽 `760vp` 并补齐窄屏折行防护。
- **单元测试（`BangumiUnit.test.ets`）**：新增 2 组响应式断点、挖孔计算、半模态类型、底部留白与转场视口守卫测试；`globalUserAgentMatchesBangumiSpecAndVersion` 改用 `BuildProfile.VERSION_NAME` / `VERSION_CODE` 校验默认值（总计 23/23 通过）。

## 版本号单一权威源统一
- **编译期与构建同步（`Constants.ets`、`hvigorfile.ts`）**：以 `AppScope/app.json5` 为唯一权威源，`ApiConstants.APP_VERSION` / `APP_VERSION_CODE` 改为读取 Hvigor 生成的 `BuildProfile.VERSION_NAME` / `VERSION_CODE`，`USER_AGENT` 复用 `ApiConstants.buildUserAgent(ApiConstants.APP_VERSION)` 消除重复模板与硬编码；根 `hvigorfile.ts` 新增 `syncModulePackageVersion`，在评估阶段按需自动同步 `entry/oh-package.json5` 的 `"version"` 字段（已随 `app.json5` 自动同步为 `0.2.0`）。

## 分层应用图标规范化与媒体资源清理
- **全局分层图标配置（`AppScope/app.json5`、`entry/src/main/module.json5`、`AppScope/resources/base/media/`）**：`AppScope/app.json5` 改用 `"icon": "$media:layered_image"` 并移除 `module.json5` 重复的 `EntryAbility.icon`；迁移 `layered_image.json` 至 `AppScope/resources/base/media/`，生成严格合规的 `1024×1024` 无圆角无内边距 `background.png`（`Format24bppRgb` 纯色 `#101012`）与 `foreground.png`（`Format32bppArgb` 透明底完整构图）。
- **清理冗余与不合规资源（`entry/src/main/resources/`）**：删除 `app_icon.png`、`favicon.ico`、`logo_1024.png`、`icon.png`、`dark/media/startIcon.png` 及旧 `entry` 分层文件（HAP 体积缩减约 `1 MB`）；`base/media/startIcon.png` 重制为 `256×256` 无粉边无预裁圆角方图。
- **同源应用内 Logo 组件（`CommonComponents.ets`）**：因 ArkUI `Image` 不直接渲染分层 JSON，新增 `BgmAppIcon` 以 `Stack` 复用同源 `AppScope` `$r('app.media.background')` 与 `$r('app.media.foreground')`（零额外图片），替换 `Index.ets`、`SettingsPage.ets`（×2）、`TimelineTabView.ets`（×2）与 `AuthSheet.ets` 共 6 处引用。
