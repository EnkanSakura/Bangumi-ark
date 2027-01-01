# CHANGELOG.md — 未提交累计净变更

- **基准提交（HEAD）**：`bacee95`（`ci: add unsigned HAP build workflow and scope changelog rules`）
- **合并规则**：按 `AGENTS.md` 第 9 条，每轮结束依据 `ROUND_CHANGE.md` 合并更新，去除重复修改与已被后续方案覆盖的中间状态。

## 存储与缓存架构重构、非 `/l/` 图片策略与通用看图器（已提交 `bf86e62`）
- **原生 `RelationalStore` 数据层（`LocalDatabase.ets`）**：新增 `bangumi_hmos.db`（`SecurityLevel.S1`），建立 `response_cache_meta`、`local_tracked`、`search_history` 三张表并完成旧 `Preferences` 平滑迁移。
- **接口响应缓存（`ResponseCacheStore.ets`）**：改用 FNV-1a 短哈希防碰撞 key（A1）、迁移至 `cacheDir/bgm_response_cache/`（B1），引入 `120 条 / 4 MB` 内存 LRU、防抖单并发原子 `.tmp → rename` 落盘、`clearEpoch` 防竞态与基于 SQL 的 LRU/过期淘汰（`14 天 / 400 份 / 50 MB`，C3），全链路异步化（D2）。
- **代理图片缓存与非 `/l/` 策略（`ProxyImageLoader.ets`、`BgmNetworkImage.ets`、`HtmlParser.ets`、`ImmersiveHelper.ets`）**：新增 `100 MB` 磁盘缓存与引用计数安全释放；非看图器场景屏蔽 `/l/`（封面 `/c/`、头像 `/m/`），按视图尺寸等比降采样并设 `64 MB` 解码内存上限。
- **通用图片查看器（`ImageViewer.ets`）**：由 `HdImageViewer.ets` 更名重构为单/多图复用组件（`Swiper`），采用四角悬浮控件（左上返回、左下 `X/N` + `查看原图`、右下 `SaveButton` + 分享），支持单击显隐、双击焦点缩放、双指缩放、缩放态平移与 `1x` 原生 UDMF 跨应用拖拽，同步替换详情页 3 处调用点。
- **生命周期、设置页与测试（`EntryAbility.ets`、`AppSessionStore.ets`、`SettingsPage.ets`、`BangumiUnit.test.ets`）**：接入 `onBackground` / `onMemoryLevel` 缓存释放与全量清理；设置页补齐磁盘统计与 MB/KB 格式化；新增缓存、降采样与看图器纯函数单测（26/26 通过）。

## 独立原图缓存与生命周期治理（`A1 / B1 / C3 / D1 / E1`）
- **独立原图缓存池（`OriginalImageCache.ets`、`LocalDatabase.ets`）**：
  - `bangumi_hmos.db` 升级至 `DB_VERSION = 2`，新增 `original_image_meta` 表与 `last_access_at` / `created_at` 索引。
  - 原图（`/l/`）独立落盘 `cacheDir/bgm_original_image_cache/`（原子 `.tmp` → `rename`），配备热内存字节 LRU（`3 张 / 16 MB`）与真 LRU 磁盘淘汰（`TTL 7 天`、`60 张`、`150 MB`；`CRITICAL` 低内存减半阈值），命中节流刷新 `last_access_at`。
  - 统一清理 `cacheDir/bgm_hd_share/` 分享/拖拽临时文件（`> 10 分钟` 或总量 `> 30 MB`）。
- **秒开缓存原图与生命周期联动（`ImageViewer.ets`、`EntryAbility.ets`、`AppSessionStore.ets`、`SettingsPage.ets`）**：
  - `ImageViewer` 打开时优先探测 `OriginalImageCache`（内存 → 磁盘），命中直接展示原图并显示 `原图 XXX KB`（零预览解码、零二次网络请求）；`查看原图` 与 `8B` 保存/分享统一走 `OriginalImageCache.load()`。
  - `EntryAbility` 在 `onCreate` 初始化，在 `onBackground()` / `onMemoryLevel()` / `onDestroy()` 释放热内存并调度原图与临时文件淘汰；`AppSessionStore` 各清理入口同步清空原图与临时目录。
  - `SettingsPage` 摘要与缓存管理弹层新增「原图缓存：X 份 (Y MB)」统计，并与「清理图片缓存」联动。

## 图片查看器玻璃光感与保存流程优化（`ImageViewer.ets`）
- **实时毛玻璃材质**：针对 API 26 `uiMaterial.ImmersiveMaterial` 在 `bindContentCover` 模态层普通容器内不绘制模糊与高光的平台限制，改为随 `materialStyle` 联动的实时 `backgroundBlurStyle`（`BlurStyle.Thin`/`Regular` + `ThemeColorMode.DARK` + `AdaptiveColor.AVERAGE` + `BlurStyleActivePolicy.ALWAYS_ACTIVE`）+ 暗玻璃底色 + `0.6` 高光细描边 `#47FFFFFF` + 轻阴影；关闭材质时回退深色半透明底。
- **状态胶囊与安全保存按钮对齐**：已加载 `原图 XXX KB` 改用非禁用 `Row` 胶囊消除置灰发虚；`SaveButton` 底置同款毛玻璃圆形背板，顶层设为官方允许最低透明值 `#1A000000` 并去除边框，外观与分享圆钮一致且通过安全控件校验。
- **原子保存、实例释放与授权超时保护**：保存流程改为官方 `MediaAssetChangeRequest.createAssetRequest` + `addResource(ResourceType.IMAGE_RESOURCE, bytes)` + `helper.applyChanges(...)` 原子提交（避免写入中断留下 0 字节脏资产），在 `finally` 中安全调用 `helper.release()`；新增 `awaitOriginalWithTimeout(..., 8000)` 为保存/分享自动补拉原图加上 `8 s` 超时回退保护，防止弱网拖过安全控件临时授权有效期。

## 版本与设备范围调整（`AppScope/app.json5`、`entry/oh-package.json5`、`entry/src/main/module.json5`、`AppSessionStore.ets`）
- 版本号同步调整为 `0.2.2`（`versionCode: 202000`）。
- `entry/src/main/module.json5` 中 `deviceTypes` 收敛为 `["phone"]`（移除 `tablet` 与 `2in1`），`AppSessionStore.syncSystemBarColor()` 同步移除 `2in1` 分支判断。

## 单元测试（`BangumiUnit.test.ets`）
- 新增 `originalImageCacheEvictionAndKeysWork` 覆盖 key 唯一性、扩展名、空闲 TTL、数量上限 LRU 与总字节上限淘汰（27/27 通过）。
