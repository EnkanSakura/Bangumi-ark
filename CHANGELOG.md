# CHANGELOG.md — 未提交累计净变更

- **基准提交（HEAD）**：`87fa02b`（`chore: remove unused deviceInfo import and align deviceTypes`）
- **合并规则**：按 `AGENTS.md` 第 9 条，每轮结束依据 `ROUND_CHANGE.md` 合并更新，去除重复修改与已被后续方案覆盖的中间状态。

## 日志、帖子与单集讨论富文本渲染及贴贴展示
- **富文本模型与解析（`BangumiModels.ets`、`RichContentParser.ets`、`HtmlParser.ets`）**：
  - `TopicReplyItem`、`TopicDetailData`、`BlogDetailData` 新增可选 `contentHtml?: string`、`reactions?: ReactionItem[]`，保留 `content: string` 兼容旧缓存。
  - 新增 `RichContentParser.ets`，实现平衡标签提取、安全 URL/颜色校验、深浅色字体自适应、站内/站外链接分类、200 条 LRU 内存解析缓存，以及 `div.likes_grid` + `data_likes_list`（含 `bgm`/`tv`/`tv_vs`/`tv_500` 数字表情 ID 映射）解析与合并；支持段落、自适应图片（`lain.bgm.tv/pic/photo/l/` 预览走 `/r/800/pic/photo/l/`）、行内表情、引用块、代码块、列表、分割线、富文本样式及防剧透黑幕分组。
  - `HtmlParser.parseCommentFloors`、`parseTopicDetail`、`parseBlogDetail` 改用平衡提取修复嵌套 `<div>` 正则截断 Bug，保留纯图/纯表情/纯贴贴楼层并剥离正文重复的 `likes_grid`。
- **Cookie 复用与代理 GIF 动图缓存（`BangumiRepository.ets`、`ProxyImageLoader.ets`）**：
  - `fetchTopicDetail` 与 `fetchBlogDetail` 复用已同步登录 Cookie（仅携带至 Bangumi 官方域名）。
  - `ProxyImageLoader` 新增 `isAnimatedCandidateUrl` 与 `ensureLocalFileUri`，自定义代理下将 `.gif` 落盘为 `file://` URI 保留动图播放，并纳入磁盘统计与 LRU 淘汰。
- **纯原生富文本渲染与路由接入（`BgmRichContentView.ets`、`RichLinkNavigator.ets`、`BlogDetailPage.ets`、`TopicDetailPage.ets`、`TopicDetailViewModel.ets`、`SubjectDetailSheets.ets`、`SubjectDetailPage.ets`、`EpisodeDetailPage.ets`）**：
  - 新增 `BgmRichContentView`（原生 `Text`+`Span`+`ImageSpan`+`Image` 混排，无网页兜底入口）与只读 `BgmReactionsBar` 贴贴胶囊；支持防剧透黑幕点击单段切换显隐、图片失败重试及点击拉起 `ImageViewer` 多图画廊（含 `bindSheet` 内独立 `bindContentCover` 防止层级遮挡）。
  - 新增 `openRichLink`：站内链接原生路由跳转，站外链接打开系统浏览器；旧纯文本缓存自动静默重拉升级。

## 设置「关于」半模态面板与轻启更新检查
- **常量与轻启更新服务（`Constants.ets`、`QuietStartUpdateService.ets`、`Index.ets`）**：
  - `ApiConstants` 补充包名、许可证标识、仓库/致谢链接与轻启商店常量（`QUIETSTART_APP_ID = 920`、`QUIETSTART_CHANNEL = 'stable'`、`com.tonghongxiang.hapstore`）。
  - 新增 `QuietStartUpdateService.ets`（严格遵循 `https://quietstart.store/developer` 规范，不携带 Bangumi 凭据、不走 Bangumi 自定义代理、严格校验响应字段与 `v1:` `intent`）；`Index.onPageShow()` 执行单次静默启动检查，`onPageHide()` 取消未完成启动检查；发现新版本弹出主题色确认弹窗拉起轻启，未安装轻启时（`16000001` / `16000019`）回退至校验后的 GitHub / Gitee 发布页。
- **「关于」卡片与半模态面板（`SettingsPage.ets`）**：
  - 外层「关于」卡片新增 `v{version} ({versionCode})` 徽章、简短说明与右箭头，点击复用既有 `bindSheet` 打开「关于 BangumiArk」半模态面板，并扩展设置页搜索关键词。
  - 面板内按标签与控件严格分行排布：品牌头部、轻启版本更新（手动检查更新 + 打开轻启商店页）、应用与运行信息、核心功能特性、项目链接与反馈（GitHub / Releases / Issues / Bangumi 官网）、`MITNA-1.1.471` 许可证中文摘要与在线全文链接、致谢（`czy0729/Bangumi`、`bangumi/api`、`Anitabi`）、隐私与免责声明，以及一键复制脱敏环境信息按钮。

## 版本配置变更（工作区已有未提交改动）
- `AppScope/app.json5` 与 `entry/oh-package.json5` 版本已调整为 `0.2.3`（`versionCode: 203000`）。

## 单元测试（`BangumiUnit.test.ets`）
- 新增 `BangumiRichContentSuite` 与 `BangumiQuietStartSuite`（31/31 通过）。
