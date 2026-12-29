# ets

[English](./README_en.md)

## 概述
`entry` HAP 模块的 ArkTS / ArkUI V2 源码根目录，采用清晰的 MVVM 分层，将常量令牌、入口能力生命周期、数据模型与仓库、基础设施工具、ViewModel、复用/页签视图以及导航页面解耦。

## 子目录与边界
- [common](./common/README.md) - 只读 API/路由/业务枚举常量、HarmonyOS 间距与布局令牌，以及带 WCAG 对比度校准的深浅色 `CustomTheme` 预设。
- [entryability](./entryability/README.md) - Stage 模型 `EntryAbility` 入口，负责窗口全屏沉浸、挖孔与避让区监听、深浅色同步及存储初始化。
- [model](./model/README.md) - `@ObservedV2` 设置模型、Bangumi/Anitabi 实体类、路由参数类型，以及无状态 `BangumiRepository` API/HTML/缓存门面。
- [utils](./utils/README.md) - HTML 解析器、Cookie 域隔离 `HttpClient`、沉浸材质与滚动隐显工具、一镜到底转场、ArkData 首选项、代理图片加载器、沙箱 JSON 缓存、时间格式化与 WebDAV/备份同步。
- [viewmodel](./viewmodel/README.md) - `AppSessionStore` 全局单例与 12 个功能 ViewModel，实现缓存优先加载、请求版本防竞态、乐观更新与响应式断点计算。
- [views](./views/README.md) - 五大主 Tab 视图（发现 / 时间胶囊 / 进度 / 超展开 / 时光机）及位于 [views/components](./views/components/README.md) 的共享 UI 组件。
- [pages](./pages/README.md) - `Index.ets` 根 `HdsNavigation` 容器与 19 个已在 `router_map.json` 注册的 `HdsNavDestination` 二级页面。
