# AGENTS.md — Bangumi-hmos 开发约束

本文件记录本项目经确认必须严格遵守的开发约束。任何功能开发、样式调整、重构与验证均须先核对以下条目：

## 1. SDK 与技术栈兼容性
- 工程兼容 HarmonyOS **API 26**（`compatibleSdkVersion: 26.0.0`，`targetSdkVersion: 26.0.1`）。
- 严格使用原生 **ArkTS / ArkUI V2**（`@ComponentV2` / `@ObservedV2` / `@Local` / `@Param` / `@Trace`）与官方 `@kit.UIDesignKit` 控件（`HdsNavigation`、`HdsNavDestination`、`HdsTabs`、`ChipGroupV2`、`CapsuleSegmentButtonV2`、`SubHeaderV2`、`HdsColorPicker` 等）。
- 禁止混用 V1/V2 状态装饰器，禁止退化为自绘假标题栏或仿原生控件。

## 2. 沉浸式与视觉规范
- **全应用统一窗口全屏布局**（`setWindowLayoutFullScreen(true)`），不隐藏系统避让区（状态栏 / 导航指示条），允许滚动内容沉浸到状态栏与标题栏下方。
- 主界面与全部二级页面统一采用 **沉浸光感材质**（`hdsMaterial.MaterialType.IMMERSIVE` + `ScrollEffectType.IMMERSIVE_GRADIENT_BLUR` + `uiMaterial.ImmersiveMaterial`），子页签胶囊同样使用沉浸光感材质，且保持静止态与滑动中视觉通透连贯。
- 底部悬浮页签（`HdsTabs`）、标题栏与子页签栏支持上滑隐显；从顶部位置向上滑动一小段距离即应开始隐藏。
- 深色 / 浅色模式均需保证文字可读性与默认顶部零遮挡，主题色支持 `WithTheme` 实时切换与 WCAG 2.1 对比度校准。

## 3. 官方文档驱动开发
- 编码或调用新 API 前，优先查阅鸿蒙官方文档中心索引（`https://developer.huawei.com/config/llms.txt` → 对应二级 `docs-*.txt`）及本地 SDK `.d.ts` 声明文件，严禁凭记忆猜测 API 签名、枚举值或 `sys.symbol` 资源名。

## 4. 页面布局与设置页规范
- **设置页**：参考 `czy0729/Bangumi` 分组与搜素架构；**标签文字与交互控件（`Toggle` / `Button` / `SegmentControl` / 输入框）必须严格分行排布**，避免单行拥挤。
- **发现页与频道页**：参考 `czy0729/Bangumi` 信息结构；发现页组合容器背景透明、视觉连续无块状分隔，基本功能导航铺满页面宽度；频道页依次展示「注目榜 / 好友最近关注 / 最新日志 / 最新帖子 / 标签」。

## 5. 网络、代理与安全
- 源码默认代理地址固定为 `127.0.0.1:7890`（`proxyEnabled` 默认 `false`），**严禁在源码或默认值中硬编码 `10.0.2.2` 等模拟器调试地址**。
- 内置 `ArkWeb` 网页登录同步的 Cookie 仅允许对 Bangumi 官方域名（`bgm.tv` / `bangumi.tv` / `chii.in`）请求头携带，禁止写入日志，且发布/调试包均保持关闭 `setWebDebuggingAccess`。

## 6. 缓存与冷启动体验
- 核心列表与频道接口（每日放送、各频道近期注目、时间胶囊、进度、超展开、时光机、频道页、排行榜、新番、目录、年鉴、标签、日志、小组）必须持久化缓存最近一次成功请求的数据。
- 冷启动与页面进入时优先读取本地缓存即时渲染，后台静默刷新；弱网或断网时保留缓存内容，不得卡死在加载页或清空已展示内容。

## 7. 设备操作与质量验收纪律
- **默认仅操作本地模拟器（`127.0.0.1:*`）**；未经用户当轮明确授权，不得对局域网真机（如 `192.168.1.3:27349`）执行任何 `hdc` 安装/卸载/调试命令。
- 每次代码变更完成后必须依次通过：
  1. `trap_scan.mjs`（ArkUI 常见陷阱扫描，0 命中）
  2. `hvigorw assembleHap` 签名构建
  3. Hypium 本地单元测试
  4. DevEco CodeLinter 静态检查（0 错误 / 0 警告）
  5. 模拟器真实截图验收（深色/浅色与关键交互状态均须用 `read_file` 查看确认）

## 8. 技能管理与沟通规范
- 项目专属技能统一存放在项目目录 `.agents/skills/` 内，不随意污染全局目录。
- 遇到不确定的产品或设计决策时，先向用户提问确认，再动手实现。
