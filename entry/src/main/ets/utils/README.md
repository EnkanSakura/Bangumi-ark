# utils

[English](./README_en.md)

## 概述
核心基础设施工具层，提供 Bangumi HTML 解析（`HtmlParser.ets`）、严格 Cookie 域隔离与代理支持的 HTTP/HTML/二进制网络请求（`HttpClient.ets`）、沉浸光感材质与滚动隐显检测（`ImmersiveHelper.ets`）、`HdsNavigation` 卡片展开一镜到底转场（`LongTakeTransition.ets`）、ArkData 首选项存储（`PreferencesStore.ets`）、内存 `PixelMap` 代理图片加载（`ProxyImageLoader.ets`）、沙箱 JSON 持久化缓存（`ResponseCacheStore.ets`）、相对/绝对时间格式化（`TimeFormatHelper.ets`）以及 WebDAV/剪贴板/沙箱备份同步（`WebDavSyncService.ets`）。

## 接口
- `[HtmlParser.ets:HtmlParser]` — 纯静态正则/字符串解析方法：`normalizeImageUrl`、`decodeEntities`、`stripHtml`、`parseRakuenTopics`、`parseCommentFloors`、`parseTopicDetail`、`parseEpisodeReplies`、`parsePaginationInfo`、`isGuestTimelineHtml`、`isUserNotFoundHtml`、`parseTimelineEvents`、`parseTimelinePage`、`parseSubjectComments`、`parseBlogList`、`parseChannelFeatured`、`parseChannelFriends`、`parseChannelDiscuss`、`parseChannelTags`、`parseChannelPage`、`parseCatalogList`、`parseGroupList`、`parseTagCloud`、`parseYearbook`、`parseBlogDetail`、`parseGroupDetail`、`parseSubjectBlogs`、`parseSubjectTopics`、`parseCatalogDetail`。
- `[HttpClient.ets:HttpResult]` / `[HttpClient.ets:PingResult]` — HTTP 与连通性诊断结果类。
- `[HttpClient.ets:HttpClient]` — 静态方法：`setTimeouts`、`getConnectTimeoutMs`、`getReadTimeoutMs`、`getAppVersion`、`getUserAgent`、`setUserAgentVersion`、`applyUserAgent`、`getApiCacheCount`、`resetApiCacheCount`、`resolveProxyOption`、`isCustomProxyActive`、`getJson`、`postJson`、`putJson`、`patchJson`、`getBinary`、`getHtml`、`pingUrl`。
- `[ImmersiveHelper.ets:ScrollHideDetector]` — 滚动增量检测器（`onDidScroll(scrollOffset, currentYOffset, onToggleHidden)`、`reset()`）。
- `[ImmersiveHelper.ets:ImmersiveHelper]` — `isImmersiveSupported`、`buildTitleBarControlMaterial`、`buildSheetMaterial`、`buildSheetRadius`、`buildSelectButtonMaterial`、`buildSelectMenuMaterial`、`buildHdsMaterialEffect`、`titleBarTotalHeight`、`buildTitleBarStyle`、`triggerLightHaptic`、`isOnWifiOrUnmetered`、`shouldSkipBackgroundRefresh`、`pickImageUrl`。
- `[LongTakeTransition.ets:LongTakeTransitionManager]` — 单例（`getInstance()`）与 `CardRectSnapshot`、`LongTakeTargetCallbacks`、`LongTakeTransform`；静态方法 `computeInitialTransform`、`createSpringCurve`、`hasViewportChangedSignificantly`；实例方法 `updateHostOrigin`、`getHostOriginX/Y`、`captureCardRect`、`clearPending`、`registerTarget`、`unregisterTarget`、`createCustomTransition`。
- `[PreferencesStore.ets:PrefKeys]` / `[PreferencesStore.ets:PreferencesStore]` — 11 个首选项键（`ACCESS_TOKEN`、`CACHED_USER`、`SEARCH_HISTORY`、`LOCAL_TRACKED`、`PROXY_ENABLED`、`PROXY_HOST`、`PROXY_PORT`、`APP_SETTINGS`、`WEBDAV_CONFIG`、`WEB_COOKIE`、`LAST_TAB_INDEX`）及静态方法 `init`、`getFilesDir`、`getString`、`putString`、`remove`。
- `[ProxyImageLoader.ets:ProxyImageLoader]` — `getCached`、`getCacheCount`、`getEstimatedCacheKb`、`clearCache`、`load`。
- `[ResponseCacheStore.ets:ResponseCacheStore]` — `init`、`sanitizeKey`、`getText`、`setText`、`clearAll`、`getEntryCount`、`getTotalSizeKb`、`getEntryAgeMinutes`、`isFresh`。
- `[TimeFormatHelper.ets:TimeFormatHelper]` — `formatDisplayTime(rawInput, mode, nowMs?)`。
- `[WebDavSyncService.ets:BackupPayload]` / `[WebDavSyncService.ets:SyncActionResult]` / `[WebDavSyncService.ets:BackupCodec]` / `[WebDavSyncService.ets:WebDavSyncService]` — `buildBackupJson`、`buildSettingsOnlyJson`、`parseBackupJson`、`copyTextToClipboard`、`saveSandboxBackupFile`、`readSandboxBackupFile`、`testConnection`、`uploadBackup`、`downloadBackup`。

## 不变量
- `[HttpClient.ets:HttpClient.getHtml]` — **仅**当小写化 URL 等于或以 `https://bgm.tv/`、`https://bangumi.tv/`、`https://chii.in/` 开头时才携带 `Cookie` 请求头（排除 `http://` 与子域），且 Cookie 值永不写入日志。
- `[HttpClient.ets:HttpClient.resolveProxyOption]` — 不硬编码任何代理主机/端口；读取 `PROXY_ENABLED`/`PROXY_HOST`/`PROXY_PORT`（默认 `'0'`、`''`、`''`），仅当启用为 `'1'`、主机非空且端口在 `1..65535` 时返回自定义 `http.HttpProxy`，否则返回 `true`（使用系统代理）。
- `[HttpClient.ets:HttpClient.setTimeouts]` — 连接超时钳制在 `5..60s`、读取超时钳制在 `5..90s`；`pingUrl` 固定 `8000ms` 超时并将 HTTP `200..399` 视为 `ok`。
- `[HtmlParser.ets:HtmlParser]` — 无状态纯解析器：`normalizeImageUrl` 将 `http://` 与 `//` 升级为 `https://`；`decodeEntities` 处理固定 11 种实体；`parsePaginationInfo` 与 `parseTimelinePage` 保证空页 `hasMore = false`；`findFirstBoundary` 避免嵌套 `<span>` 截断；条目上限为注目 15、超展开 80、时间胶囊 40、年鉴 18 板块 × 24 去重条目、标签云 120。
- `[ImmersiveHelper.ets:ScrollHideDetector.onDidScroll]` — `currentYOffset <= 4` 时强制 `hidden = false`；忽略 `|scrollOffset| <= 0.2`；累计下滑 `>= 6` 触发隐藏、上滑 `>= 4` 触发显示。
- `[ImmersiveHelper.ets:ImmersiveHelper.buildTitleBarStyle]` — 组合 `ScrollEffectType.IMMERSIVE_GRADIENT_BLUR`、透明背景与 `originalStyle.maskExtraHeight: 0`；`buildSheetMaterial` 始终使用 `ULTRA_THICK`；`buildSheetRadius` 在 `<= 0` 时默认 `24vp`；`shouldSkipBackgroundRefresh` 在 `!hasCachedData` 时永不跳过。
- `[LongTakeTransition.ets:LongTakeTransitionManager]` — `reduceMotion` 为 `true` 时返回 `undefined`；仅接管 `RouteNames.SUBJECT_DETAIL` 的 `PUSH`/`POP`；视口变化 `>= 48vp` 时跳过过时 `POP` 动画；以 `finished` 标记加兜底定时器（push `560ms`/`700ms`，pop `520ms`/`620ms`）保证 `safeDone()` 与 `proxy.finishTransition()` 至多执行一次。
- `[PreferencesStore.ets:PreferencesStore]` — 使用 ArkData 库 `'bangumi_hmos_prefs'`；`init` 始终记录 `context.filesDir`；未初始化或非字符串时 `getString` 安全返回 `defaultValue`。
- `[ProxyImageLoader.ets:ProxyImageLoader]` — 内存缓存上限 `MAX_CACHE_SIZE = 140`（FIFO 淘汰）并以 `inflight` 去重并发请求。（注：FIFO 淘汰时仅删除键未调用 `release()`，解码失败可能残留 `byteSizes` 项。）
- `[ResponseCacheStore.ets:ResponseCacheStore]` — 存储路径为 `${filesDir}/bgm_response_cache/<sanitized>.json`（非 `[a-zA-Z0-9._-]` 替换为 `_`，截断至 96 字符）；跳过 `<= 0` 或 `> 4MB` 的磁盘读取与 `=== 0` 或 `> 2M` 字符的写入；`maxAgeMinutes <= 0` 时 `isFresh` 返回 `false`。
- `[TimeFormatHelper.ets:TimeFormatHelper.formatDisplayTime]` — 相对时间解析优先于 `YYYY-M-D[ H:mm]`；无法解析时返回去空白原文。
- `[WebDavSyncService.ets:BackupCodec.parseBackupJson]` — 要求 `{` 开头 JSON 且至少包含 `settings`、`localTracked`、`searchHistory` 之一；`WebDavSyncService` 在 `cfg.isConfigured()` 且 `username` 非空时发送 Basic Auth。

## 副作用
- `[HttpClient.ets:HttpClient]` — 发起出站 HTTP/HTTPS 请求（`finally` 中销毁 `http.createHttp()`）、读取代理首选项、更新静态超时/UA/`responseCacheCount` 并写入 `hilog`（`0x0B60`/`BgmHttpClient`）。
- `[ImmersiveHelper.ets:ImmersiveHelper]` — 触发 14ms 触感微振（`vibrator.startVibration`）、同步查询网络能力（`connection.getDefaultNetSync/getNetCapabilitiesSync`）并缓存 `supportedCached`。
- `[LongTakeTransition.ets:LongTakeTransitionManager]` — 更新单例转场状态与宿主原点、通过 `getComponentUtils().getRectangleById` 读取组件坐标、管理 `setTimeout` 并调用 `proxy.finishTransition()` 及入场/退场回调。
- `[PreferencesStore.ets:PreferencesStore]` — 打开 `'bangumi_hmos_prefs'`、缓存 `filesDir`、执行同步写/删并异步 `flush()`，通过 `hilog` 记录错误/警告（不打印值）。
- `[ProxyImageLoader.ets:ProxyImageLoader]` — 通过 `HttpClient.getBinary` 下载字节、通过 `image.createImageSource` 解码 `PixelMap`（并释放 `ImageSource`），维护 `cache`/`byteSizes`/`inflight`（`clearCache()` 会调用 `pm.release()`）。
- `[ResponseCacheStore.ets:ResponseCacheStore]` — 在 `${filesDir}/bgm_response_cache` 执行同步 `CoreFileKit` 读写删并维护静态 `memoryCache`。
- `[TimeFormatHelper.ets:TimeFormatHelper]` / `[WebDavSyncService.ets:BackupCodec]` — 读取系统时钟（`Date.now()` / `new Date().toISOString()`）。
- `[WebDavSyncService.ets:WebDavSyncService]` — 读写系统剪贴板（`pasteboard`）、同步读写沙箱文件 `${filesDir}/bangumi_hmos_backup.json`、发起带可选 Basic Auth 的 WebDAV `OPTIONS`/`PUT`/`GET` 请求。

## 验证
- DevEco Studio Local Test（Hypium）：运行 `entry/src/test/BangumiUnit.test.ets`（覆盖 `HttpClient`、`HtmlParser`、`ImmersiveHelper`、`ScrollHideDetector`、`LongTakeTransitionManager`、`ResponseCacheStore`、`TimeFormatHelper`、`BackupCodec`）。
- 构建验证：`hvigorw assembleHap`
