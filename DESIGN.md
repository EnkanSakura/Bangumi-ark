# Bangumi HarmonyOS 设计规范（DESIGN.md）

> 依据 HarmonyOS API 26 官方设计规范（`docs-ux-design` / `docs-capabilities` / `docs-references`）与 `https://bgm.tv/` 视觉基因，采用原生 ArkUI V2 + UIDesignKit 构建。

## 一、设计六行基准

1. **用户与任务**：Bangumi 番组计划用户在 HarmonyOS 手机端完成「刷每日放送与高分榜、看全站时间胶囊动态、一键点亮追番格子、逛超展开热帖与单集讨论、管理个人时光机与全量应用设置」五大核心任务。
2. **主角与主动作**：
   - 发现：每日放送海报架 + Bangumi 基本功能导航（排行榜 / 新番 / 目录 / 年鉴 / 标签 / 日志 / 小组 / 搜索 / 超展开 / 时光机，参考 `czy0729/Bangumi`）+ 各频道近期注目横滑卡片（按屏宽自动 6/10/15 张，频道标题同行右侧小三角直达频道页）；顶栏菜单直达原生全站搜索与刷新。
   - 频道页（`ChannelPage`）：注目榜、好友最近关注（支持内置 `ArkWeb` 登录同步 Cookie；未绑定时可展示同频道全站最新收藏兜底）、最新日志、最新帖子、标签。
   - 时间胶囊：全站实时动态流；原生 `ChipGroupV2` 筛选条嵌入标题栏底部并在下滑时自动隐藏。
   - 进度：极简专注的 Bangumi 五态章节进度格子工作台（已移除绑定 Token 入口）；原生 `Progress` 进度条 + 点击点亮 / 长按批量或看单集讨论。
   - 超展开：紧凑社区话题流（支持关键词屏蔽）；原生 `ChipGroupV2` 频道条 + 原生 `Search` 筛选。
   - 时光机：仅展示「我的」个人档案与收藏；顶栏原生菜单直达「应用设置」。
3. **基线与偏离**：
   - 基线：窗口全屏布局沉浸式（`setWindowLayoutFullScreen(true)`，不隐藏避让区）+ 官方 `@kit.UIDesignKit` `HdsNavigation` / `HdsNavDestination` **透明+渐变模糊原生标题栏**（`ScrollEffectType.IMMERSIVE_GRADIENT_BLUR`，顶部默认静止态 `originalStyle` 零模糊零外扩遮罩 `maskExtraHeight: 0, blurRadius: 0` + `blurEffectiveStartOffset: 8vp` 且动态 `topContentOffset = topAvoidHeight + 56 (+ 48)`，确保深浅双模默认顶部绝不遮挡或模糊下方内容；上滑浏览时标题栏与 `bottomBuilder` 子页签栏通过 `dynamicHideTitleBar(HideMode.SCROLL_UP)` 随内容滑出隐藏）+ `HdsTabs` 悬浮式光感底部页签 + `BgmImmersiveRefresh` 沉浸安全下拉刷新（加载圈精准渲染于标题栏/子页签下方）+ 官方 `WithTheme` / `ThemeControl.setDefaultTheme` 应用级动态换肤（8 套精选浅/深双校准主题色 + 自定义十六进制 Hex 主题色、WCAG 对比度实时校验、12 色二次元快捷色板、历史收藏色、API 26 原生 `HdsColorPicker` 调色器）。
   - 多端一多架构：小屏（`sm`）采用悬浮底部 `HdsTabs`；折叠屏展开态（`md`、`84vp`）与三折叠/平板大屏（`lg`、`168vp`）将左侧导航栏独立于 `HdsNavigation` 左侧，彻底避免标题栏与侧栏重叠，并支持发现双列排行、进度双列卡片、条目详情双栏布局与大屏信息流最大宽居中约束。
   - 原生控件体系：严格遵守 HarmonyOS 官方控件规范——标题栏与页签使用 `HdsNavigation` / `HdsNavDestination` / `HdsTabs`，标签筛选使用 `ChipGroupV2`，单选切换使用 `CapsuleSegmentButtonV2`，分组标题使用 `SubHeaderV2`，搜索输入使用原生 `Search`，半模态详情使用 `bindSheet` + `ULTRA_THICK` 沉浸光感材质，正文按钮使用 `ButtonType.Capsule` + `ButtonStyleMode`。
4. **设置页信息架构（参考 `czy0729/Bangumi`）**：
   - 顶部原生 `Search` 实时过滤设置分类与项；主列表采用 `ListItemGroup` + `SubHeaderV2` 清晰分组（外观 / 文字与语言 / 内容偏好 / 页面模块 / 系统与网络 / 同步与账户 / 关于），点击分类弹出宽敞的 `bindSheet` 详情面板。
   - 严格实行**标签与交互控件分行排布**：标题与说明文字独占上方行，开关（`Toggle`）、按钮（`Button`）、分段选择（`CapsuleSegmentButtonV2`）、主题色色板独占下方独立操作行，彻底消除挤压感。
5. **字体、色彩、主视觉**：HarmonyOS Sans 清晰字重梯级；默认 Bangumi 樱花粉 `#F09199`，支持 8 套主题色（番组樱花粉 / 晴空天蓝 / 鸿蒙极光蓝 / 若草薄荷绿 / 暮光薰衣草 / 落日琥珀橙 / 绯红石榴 / 青瓷靛蓝）+ 浅/深/跟随系统无重启切换，含 256×256 深浅双模启动页与分层桌面图标。
6. **动效与状态**：悬浮底栏采用 `HdsTabsController.applyHideAnimation / applyShowAnimation(SCROLL_ANIMATION)`，标题栏与 `bottomBuilder` 子页签栏采用 `HdsNavigation.dynamicHideTitleBar(HideMode.SCROLL_UP)` 原生联动隐现（子页签内层定高 48vp + `Alignment.Bottom` + `.renderGroup(true)` 确保动画期间文字与外框零错位）；发现/进度/搜索/时间胶囊/时光机卡片进入条目详情接入基于 `HdsNavigation.customNavContentTransition` + `ComponentUtils.getRectangleById` + `curves.interpolatingSpring` 的卡片展开一镜到底转场，同时完整保留 `HdsNavDestination` 原生透明模糊标题栏；格子点亮采用 `UIContext.animateTo` + 触感微振。

## 二、五栏导航与路由地图

| 页面 | 路由/容器 | 原生标题栏与核心控件 |
| --- | --- | --- |
| `Index`（5 栏根容器） | `HdsNavigation` + `HdsTabs` | 透明沉浸渐变模糊标题栏 + 悬浮光感 5 页签 + `WithTheme` |
| `DiscoverTabView` | Tab 0（发现） | `SubHeaderV2` + `ChipGroupV2` + 基本功能导航 + 各频道近期注目横滑卡片 |
| `ChannelPage` / `RankListPage` / `NewSeasonPage` / `CatalogListPage` / `YearbookPage` / `TagBrowserPage` / `BlogListPage` / `GroupListPage` / `WebLoginPage` | `HdsNavDestination` | 透明模糊标题栏 + 原生返回键 + `WithTheme` |
| `TimeCapsuleTabView` | Tab 1（时间胶囊） | 标题栏 `bottomBuilder` `ChipGroupV2`（下滑隐藏） |
| `ProgressTabView` | Tab 2（进度） | 原生 `Progress` + `bindSheet(ULTRA_THICK)` |
| `RakuenTabView` | Tab 3（超展开） | 标题栏 `ChipGroupV2` + 原生 `Search` |
| `TimelineTabView` | Tab 4（时光机） | 仅展示个人档案 + `SubHeaderV2` + `ChipGroupV2` |
| `SettingsPage` | `HdsNavDestination` | 透明模糊标题栏 + 原生 `Search` + `ListItemGroup` + 分类 `bindSheet`（标签/控件严格分行 + 8 主题色 + JSON/WebDAV + `127.0.0.1:7890` 代理） |
| `SubjectDetailPage` / `EpisodeDetailPage` / `CharacterDetailPage` / `PersonDetailPage` / `SearchPage` / `TopicDetailPage` | `HdsNavDestination` | 透明模糊标题栏 + 原生返回键 + `bindToScrollable` + `WithTheme` |
