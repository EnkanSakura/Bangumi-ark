<div align="center">

<img src="https://github.com/user-attachments/assets/c0077752-7b49-4c32-a2fe-4d0cc60c4fb9" alt="BangumiArk Banner" width="100%" />

# BangumiArk

**基于 HarmonyOS API 26 原生构建的 [Bangumi 番组计划](https://bgm.tv/) 客户端**

<p>
  <a href="https://github.com/EnkanSakura/Bangumi-ark/releases">
    <img src="https://img.shields.io/github/v/release/EnkanSakura/Bangumi-ark?style=flat-square&label=Release&color=F09199" alt="Release" />
  </a>
  <img src="https://img.shields.io/badge/Version-0.2.0-F09199?style=flat-square" alt="Version 0.2.0" />
  <img src="https://img.shields.io/badge/HarmonyOS-API%2026-0A59F7?style=flat-square" alt="HarmonyOS API 26" />
  <img src="https://img.shields.io/badge/ArkTS-ArkUI%20V2-317AF7?style=flat-square" alt="ArkUI V2" />
  <a href="./LICENSE">
    <img src="https://img.shields.io/badge/License-MITNA--1.1.471-red?style=flat-square" alt="License MITNA-1.1.471" />
  </a>
  <a href="https://github.com/EnkanSakura/Bangumi-ark/stargazers">
    <img src="https://img.shields.io/github/stars/EnkanSakura/Bangumi-ark?style=flat-square&color=E3791E" alt="GitHub Stars" />
  </a>
  <a href="https://github.com/EnkanSakura/Bangumi-ark/issues">
    <img src="https://img.shields.io/github/issues/EnkanSakura/Bangumi-ark?style=flat-square&color=19A97E" alt="GitHub Issues" />
  </a>
  <a href="https://github.com/EnkanSakura/Bangumi-ark/commits/main">
    <img src="https://img.shields.io/github/last-commit/EnkanSakura/Bangumi-ark?style=flat-square" alt="Last Commit" />
  </a>
</p>

<p>
  <strong>简体中文</strong> | <a href="./README_en.md">English</a>
</p>

<p>
  <a href="#项目介绍">项目介绍</a> ·
  <a href="#下载安装">下载安装</a> ·
  <a href="#功能特性">功能特性</a> ·
  <a href="#更新日志">更新日志</a> ·
  <a href="./docs/ARCHITECTURE.md">架构说明</a> ·
  <a href="#开发环境">开发环境</a> ·
  <a href="#致谢说明">致谢说明</a> ·
  <a href="#免责声明">免责声明</a>
</p>

</div>

---

## 项目介绍

**BangumiArk**（包名：`top.myon.BangumiArk`）是一款面向 **HarmonyOS API 26** 的原生 [Bangumi 番组计划](https://bgm.tv/) 客户端，支持手机（`phone`）~~、平板（`tablet`）与 PC 设备（`2in1`）~~ 。

项目全程使用原生 **ArkTS / ArkUI V2** 和官方 `@kit.UIDesignKit` 控件体系构建，结合沉浸光感材质、一镜到底卡片转场。

## 下载安装

### GitHub Releases

- 发布页：[GitHub Releases](https://github.com/EnkanSakura/Bangumi-ark/releases)

- 构建产物命名由根目录 [hvigorfile.ts](./hvigorfile.ts) 自动根据 [AppScope/app.json5](./AppScope/app.json5) 的 `versionName` 生成。

### 从源码构建安装

1. 安装支持 **HarmonyOS API 26**（`26.0.0` / `26.0.1`）的 **DevEco Studio** 与命令行工具（`hvigorw`、`hdc`）。
2. 克隆仓库并在 DevEco Studio 中打开，配置你自己的签名证书。
3. 执行构建并安装到已连接的本地模拟器或真机。

---

## 功能特性

### 主页面 Tab

| Tab | 模块 | 核心能力 |
| --- | --- | --- |
| **发现** | `DiscoverTabView` | 每日放送海报架、可自定义列数/顺序/显隐的 10 项基本功能入口、各频道近期注目横滑卡片 |
| **时间胶囊** | `TimeCapsuleTabView` | 支持「全站 / 好友 / 我的」筛选 × 10 类动态版块（吐槽、收藏、进度、日志等） |
| **进度** | `ProgressTabView` | 登录态五态章节进度，支持点击点亮、长按单集操作面板 |
| **超展开** | `RakuenTabView` | 4 频道社区话题流（小组/条目/章节/人物）、关键词实时搜索 |
| **时光机** | `TimelineTabView` | 个人档案卡，云端收藏分类矩阵（登录态）或本地追踪存档（游客态） |

### 二级路由页面（`router_map.json`）

- **条目与实体详情**：条目详情（单栏/双栏 9 板块独立加载、评分分布离散度、Anitabi 圣地巡礼地标、4 组独立半模态抽屉与日志/帖子侧栏阅读器）、单集讨论、角色详情、人物 / Staff 详情
- **浏览与发现**：频道聚合页（注目榜 / 好友最近关注 / 最新日志 / 最新帖子 / 标签）、排行榜、新番季表、目录列表与详情、年度年鉴、标签云与标签筛选、日志列表与详情、小组列表与详情、全站关键词搜索、话题详情
- **账户与设置**：内置 `ArkWeb` 网页登录 Cookie 同步页（`WebLoginPage`）、分组可搜索的设置页（`SettingsPage`，含 15 个分类半模态面板，标签与控件严格分行排布）

### 体验优化

- **沉浸光感视觉与动态换肤**：全屏布局不隐藏避让区，原生标题栏与悬浮底栏支持上滑隐显；自定义主题色）。
- **多端一多响应式**：窄屏采用底部悬浮页签，宽屏根页签自动切换为沉浸可滚并避让挖孔；条目详情在宽屏时启用双栏并列布局；宽屏抽屉支持。
- **缓存优先与弱网韧性**：核心列表、频道与详情采用沙箱 JSON 持久化缓存，进入页面先预占位并使用缓存即时渲染，后台静默并发刷新；弱网或断网时保留既有内容，单接口失败不阻断其他板块。
- **备份同步与代理配置**：支持 JSON 导入/导出和 WebDAV 同步；支持手动配置 HTTP 代理，内置多站点域名切换与连通性诊断。

更多界面设计规范请参阅 [DESIGN.md](./DESIGN.md)。

## 更新日志

当前应用版本：**`0.2.0`**（`versionCode: 200000`，以 [AppScope/app.json5](./AppScope/app.json5) 为单一权威源）。完整最新变更说明请参阅 [CHANGELOG.md](./CHANGELOG.md)。

## 开发环境

架构分层、子目录契约、全局不变量与系统验证流程请参阅 [docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md)；开发协作约束与验收纪律详见 [AGENTS.md](./AGENTS.md)。以下为本项目开发时配合使用的 **Agent Skill、MCP 与官方文档入口**（本地 `.agents/` 目录已加入 `.gitignore`，仅本机保留、不随仓库提交）：

### 核心 Skills 来源仓库

- [`HarmonyOS_Skills/harmonyos-agent-skills`](https://gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills)
- [`xiaowu5255/harmonyos-skills`](https://github.com/xiaowu5255/harmonyos-skills)
- [`open-deveco/arkts-error-solution-skills`](https://github.com/open-deveco/arkts-error-solution-skills)
- [`open-deveco/arkts-deprecated-api-solutions-skills`](https://github.com/open-deveco/arkts-deprecated-api-solutions-skills)

> 日常 `.ets` 开发、构建排查、CodeLinter 扫描、ArkUI 常见陷阱检测（`trap_scan.mjs`）及 Hypium / UI 验收均依托上述技能集提供的规范与脚本执行。

### MCP 与官方文档索引

- **HarmonyOS 官方知识库 MCP 文档**：[hosknowledgemcp 接入指南](https://developer.huawei.com/consumer/cn/doc/start/hosknowledgemcp-0000002664603963#section1310314718156)（对应 `harmonyos_developer_knowledge` / `harmonyosmcp`，配合 `deveco-mcp` 执行工程构建与调试联动）
- **官方 `llms.txt` 文档索引**：[HarmonyOS 开发者文档 llms.txt](https://developer.huawei.com/consumer/cn/doc/start/llms-0000002670606713#section946381675917)

---

## 致谢说明

- 本项目的信息架构、模块组织参考了优秀开源项目 **[czy0729/Bangumi](https://github.com/czy0729/Bangumi)**
- Bangumi 官方接口 **[bangumi-api](https://github.com/bangumi/api)**
- 圣地巡礼地标数据来源于 **[Anitabi](https://www.anitabi.cn/)**

在此致以诚挚感谢

## 免责声明

- 本项目所有数据信息均来自各种网站，不提供任何形式的媒体下载、直接播放和修改功能
- 本项目承诺不保存任何第三方用户信息
- 本项目代码仅供学习交流，不得用于商业用途，若侵权请联系
