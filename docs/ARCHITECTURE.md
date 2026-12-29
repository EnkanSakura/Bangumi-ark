# BangumiArk 架构与子目录索引

<p>
  <strong>简体中文</strong> | <a href="./ARCHITECTURE_en.md">English</a>
</p>

<p>
  <a href="../README.md">← 返回简体中文 README</a> |
  <a href="../README_en.md">English README</a> |
  <a href="../DESIGN.md">设计规范 (DESIGN.md)</a> |
  <a href="../AGENTS.md">开发约束 (AGENTS.md)</a>
</p>

本文档记录 BangumiArk 的整体分层架构、各代码包契约入口、全局不变量、全局副作用与系统验证方式。

```mermaid
flowchart LR
  Entry["EntryAbility（入口能力）"] --> Index["pages/Index（HdsNavigation）"]
  Index --> Tabs["views（五大主 Tab）"]
  Index --> Pages["pages（19 个二级路由页）"]
  Tabs --> Components["views/components（公共组件）"]
  Pages --> Components
  Tabs --> VM["viewmodel（AppSessionStore + 12 个 VM）"]
  Pages --> VM
  VM --> Repo["model/BangumiRepository（数据仓库）"]
  Repo --> Utils["utils（HTTP / HTML 解析 / 缓存 / 首选项）"]
  Utils --> Bgm["Bangumi API & Web / Anitabi API"]
  Pages --> Sync["utils/WebDavSyncService（备份同步）"]
  Sync --> WebDAV["WebDAV / 剪贴板 / 沙箱文件"]
```

## 子目录与系统边界
- [entry](../entry/README.md) - HarmonyOS `entry` HAP 模块入口（含 `src/` 生产源码与 Hypium 单元测试）。
- [entry/src/main/ets/common](../entry/src/main/ets/common/README.md) - 全局常量、API/路由/枚举元数据、间距令牌与 WCAG 对比度主题色系统。
- [entry/src/main/ets/entryability](../entry/src/main/ets/entryability/README.md) - Stage 模型 `EntryAbility` 生命周期、窗口全屏沉浸、挖孔避让与存储初始化。
- [entry/src/main/ets/model](../entry/src/main/ets/model/README.md) - `@ObservedV2` 设置模型、Bangumi/Anitabi 实体与路由参数，以及无状态 `BangumiRepository` 数据仓库。
- [entry/src/main/ets/utils](../entry/src/main/ets/utils/README.md) - HTML 解析器、Cookie 域隔离 `HttpClient`、沉浸材质与滚动隐显、一镜到底转场、`PreferencesStore`、`ProxyImageLoader`、`ResponseCacheStore`、时间格式化与 `WebDavSyncService`。
- [entry/src/main/ets/viewmodel](../entry/src/main/ets/viewmodel/README.md) - `AppSessionStore` 全局单例与 12 个功能 ViewModel（缓存优先、请求版本防竞态、乐观更新与回滚）。
- [entry/src/main/ets/views](../entry/src/main/ets/views/README.md) - 五大主 Tab 视图；公共组件位于 [entry/src/main/ets/views/components](../entry/src/main/ets/views/components/README.md)。
- [entry/src/main/ets/pages](../entry/src/main/ets/pages/README.md) - `Index.ets` 根导航容器与 19 个已注册的 `HdsNavDestination` 二级页面。

> 英文版模块契约见各目录下的 `README_en.md`。

## 全局不变量
- **技术栈约束**：仅使用 ArkTS / ArkUI V2 装饰器与官方 `@kit.UIDesignKit` 组件；禁止混用 V1/V2 状态装饰器。
- **版本号单一权威源**：`AppScope/app.json5` 为唯一权威源，构建期经 `BuildProfile.VERSION_NAME` / `VERSION_CODE` 注入 `ApiConstants` 并由 [hvigorfile.ts](../hvigorfile.ts) 自动同步至 `entry/oh-package.json5` 与 HAP 产物名。
- **安全与代理隔离**：源码默认代理为 `127.0.0.1:7890` 且 `proxyEnabled = false`（严禁硬编码 `10.0.2.2`）；`Cookie` 仅允许发送至 `https://bgm.tv/`、`https://bangumi.tv/`、`https://chii.in/` 且永不写入日志；`ArkWeb` 始终关闭 `setWebDebuggingAccess`。
- **缓存优先与容错**：所有核心列表/频道/详情页面先占位并使用本地缓存即时渲染，后台异步刷新；弱网或单接口失败不得阻断其他板块或清空既有数据。
- **窗口与避让**：统一 `setWindowLayoutFullScreen(true)`，不隐藏系统避让区；所有 `HdsNavigation` / `HdsNavDestination` 页面需避让状态栏、底部导航条与侧边挖孔。

## 全局副作用
- **网络请求**：访问 `https://api.bgm.tv`、用户选定 Bangumi 站点域名（`bgm.tv` / `bangumi.tv` / `chii.in`）、`https://api.anitabi.cn` 及用户配置的 WebDAV 服务；支持可选 `http.HttpProxy` 与 `User-Agent` 注入。
- **本地存储**：ArkData `Preferences`（`'bangumi_hmos_prefs'`，含 Token、Cookie、设置、本地追踪、搜索历史、WebDAV 配置）与沙箱文件缓存（`${filesDir}/bgm_response_cache/*.json`、`${filesDir}/bangumi_hmos_backup.json`）。
- **系统能力**：剪贴板读写（JSON 备份）、触感振动（格子点亮）、系统深浅色与状态栏样式同步、外部浏览器拉起（`startAbility`）及 `hilog`（域名 `0x0B60`）。

## 系统验证
- **静态陷阱扫描**：`node .agents/skills/hmos-arkui-develop-skill/scripts/trap_scan.mjs`（需本地安装对应 skill，目标 0 命中）
- **签名构建**：`hvigorw assembleHap`
- **本地单元测试**：DevEco Studio Local Test（`@ohos/hypium`）运行 `entry/src/test/BangumiUnit.test.ets`（当前共 23 项用例）
- **静态代码检查**：DevEco Studio CodeLinter（目标 0 错误 / 0 警告）
- **设备验收**：默认仅操作本地模拟器（`127.0.0.1:*`），按改动范围执行定向 UI / 深浅色 / 多端尺寸验证。
