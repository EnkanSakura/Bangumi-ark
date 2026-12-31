# CHANGELOG.md — 未提交累计净变更

- **基准提交（HEAD）**：`bacee95`（`ci: add unsigned HAP build workflow and scope changelog rules`）
- **合并规则**：按 `AGENTS.md` 第 9 条，每轮结束依据 `ROUND_CHANGE.md` 合并更新，去除重复修改与已被后续方案覆盖的中间状态。

## 存储与缓存架构重构（纯 HarmonyOS 原生）
- **原生 `RelationalStore` 数据层（`LocalDatabase.ets`）**：新增 `bangumi_hmos.db`（`SecurityLevel.S1`，三张表：`response_cache_meta`、`local_tracked`、`search_history`），支持事务版本迁移与启动时一次性从旧 `Preferences` 平滑迁移 `local_tracked_json` / `search_history_json` 并清理旧键；WebDAV 导入导出维持现有 JSON 备份格式兼容。
- **接口 / HTML 响应缓存（`ResponseCacheStore.ets`）**：key 改用可读前缀 + 8 位 FNV-1a 短哈希防碰撞（A1）；目录迁至 `cacheDir/bgm_response_cache/` 并清理旧目录（B1）；内存改为有界 LRU（`120` 条 / `4 MB` 字符上限）；写入改为防抖合并 + 单并发异步 `.tmp` → `rename` 原子落盘，`clearAll` 通过 `clearEpoch` 防队列回写竞态；基于 `RelationalStore` 元数据实现异步 LRU / 容量 / 过期淘汰（`> 14 天`、`> 400 份`、`> 50 MB`）及孤儿 `.tmp` 清理（C3）；读写接口全面异步化并适配 `BangumiRepository`、全部 ViewModel、详情弹层与二级页面（D2）。
- **代理图片缓存与非 `/l/` 分档策略（`ProxyImageLoader.ets`、`BgmNetworkImage.ets`、`HtmlParser.ets`、`ImmersiveHelper.ets`）**：
  - 新增 `cacheDir/bgm_proxy_image_cache/` 原始字节流磁盘缓存（原子写、`100 MB` 上限淘汰）与 `refCounts` + `pendingRelease` 引用计数安全释放。
  - **非 `/l/` 严格选档**：`HtmlParser.normalizeImageUrl`（默认 `allowLarge = false`）与 `ImmersiveHelper.pickImageUrl` 屏蔽 `/l/`，封面统一降档为 `/c/`、角色/用户/图标降档为 `/m/`；仅详情页头图保留 `coverLargeUrl` / `avatarLargeUrl` 供点击高清查看。
  - **降采样与字节上限**：`ProxyImageLoader` 按目标视图尺寸等比计算 `DecodingOptions.desiredSize` 解码，并新增 `64 MB` 解码内存总上限（实测 136 张内存由 `545.5 MB` 降至 `10.3 MB`）。
- **通用图片查看器（`ImageViewer.ets`、`SubjectDetailPage.ets`、`CharacterDetailPage.ets`、`PersonDetailPage.ets`）**：由原 `HdImageViewer.ets` 更名重构为可复用的单图/多图查看器（`ImageViewerItem[]` + `Swiper`），取消长按弹出菜单，改为四角悬浮控件（左上返回 `<`、左下 `X/N` 计数 + `查看原图`、右下纯图标圆形安全控件 `SaveButton` + Share Kit 分享）；打开先显示非 `/l/` 预览图，点击 `查看原图` 或保存/分享时自动补拉 `/l/` 原图并无缝升级显示；支持单击显隐控件、双击按落点缩放（`1x ↔ 2x`）、双指 `1x–4x` 缩放、缩放态平移及 `1x` 态原生 UDMF 跨应用拖拽（`onDragStart`）。
- **生命周期与设置页（`EntryAbility.ets`、`AppSessionStore.ets`、`SettingsPage.ets`）**：新增 `onBackground`（异步 `flush` + 清内存缓存）与 `onMemoryLevel`（低内存释放与临界档调度磁盘淘汰）；补齐 `clearAllPersonalData()` 清空接口与代理图片缓存；设置页新增代理图片磁盘缓存统计、`MB`/`KB` 自动格式化与分项两行清晰排版，并接入异步清理/备份接口。
- **单元测试（`BangumiUnit.test.ets`）**：适配 A1 哈希 key 与非 `/l/` 断言，新增 `cacheStorageLruHashEvictionAndRefCountWork`、`nonLargeImagePolicyAndDownsamplingWork` 与 `imageViewerHelpersWork`（26/26 通过）。
