# CHANGELOG.md — 未提交累计净变更

- **基准提交（HEAD）**：`97db227`（`feat: polish subject swipe hint, sheet transitions, and expand settings`）
- **合并规则**：按 `AGENTS.md` 第 9 条，每轮结束依据 `ROUND_CHANGE.md` 合并更新，去除重复修改与已被后续方案覆盖的中间状态。

## 条目详情页
- **日志 / 帖子按需全量加载**：概览页保持 `/subject/{id}` 5 条快速预览；左滑打开列表面板时优先渲染专属缓存（`subj_reviews_${id}` / `subj_topics_full_${id}`）或概览 5 条占位，后台按需加载 `/subject/{id}/reviews?page=N`（每页 10 条、滚动到底自动加载、去重、`newItems === 0` 停止分页、内联失败重试）与 `/subject/{id}/board` 全量（`parseSubjectTopics` 支持 `maxItems <= 0` 不限条数），并带请求序号防竞态覆盖。
- **双层声明式 `OVERLAY` `.bindSheet` 与样式统一**：移除列表面板内层 `Navigation(this.sheetNavStack)` 及不透明 `bg_canvas`/`bg_surface` 层，列表与阅读半模态拆分挂载至两个独立 `0×0` 兄弟锚点（均 `showInSubWindow: false`），统一采用原生 `SheetTitleOptions`、`dragBar: true`、`showClose: true` 与 `ULTRA_THICK` 沉浸光感材质。列表面板标题固定为简洁文案（`日志` / `帖子` / `条目完整信息` / `吐槽`），无动态条数；列表内点击日志/帖子在 `sheet` 模式下直接叠加顶层阅读半模态，在 `page` 模式下先收起列表半模态再 push 独立详情页。

## 时间胶囊、范围筛选与多目标卡片
- **10 分类单源驱动与 `all` 文案统一**：在 `BangumiModels.ets` 导出 `CAPSULE_CATEGORY_OPTIONS`（`全部/吐槽/收藏/进度/日志/人物/好友/小组/维基/目录`）与 `normalizeCapsuleCategory` 白名单校验，统一驱动 `TimeCapsuleViewModel`、`SettingsPage` 与 `AppSettings`（`'all'` 文案统一为 `全部`）。
- **标题栏最右侧沉浸光感 `Select` 三档筛选**：在 `Index.ets` 的 `HdsNavigation.titleBar.content.stackBuilder` 右侧挂载原生 `Select`（`全站 / 好友 / 自己`），通过 `ImmersiveHelper.buildSelectButtonMaterial` / `buildSelectMenuMaterial` 独立适配沉浸光感材质与关闭退化，移除页内重复的 `全站/好友` 分段条；标题栏副标题随 scope 切换为 `公开最新 20 条` / `好友动态` / `我的动态`。
- **严格作用域隔离与防漏全站数据**：`TimeCapsuleViewModel` 以 `@ObservedV2 CapsuleFeedState` 隔离 `10×3`（`all/friends/self`）独立状态与缓存键 `capsule_${scope}_${category}`（兼容旧数组缓存）。`all` 严格不传 Cookie 并显示 `全站动态仅展示最新 20 条`；`friends` 校验网页 Cookie 并在 `BangumiRepository.fetchTimeline` 中拦截失效 Cookie 返回的访客页 HTML（`class="guest login"` / `所有人的时间胶囊`）及 `ajax=1` 中途失效（返回 `statusCode: 401`，绝不缓存或展示全站数据）；`self` 仅依赖 Token 登录的 `currentUser.username` 请求 `/user/{username}/timeline`（无用户名直出引导，`404` 报错）；均支持 `#tmlPager` 分页去重，无数据时显示专属空态。
- **`Swiper` 横滑与全类型多目标卡片**：`TimeCapsuleTabView` 改用 `Swiper` 承载 10 个独立分类页并与顶部 `ChipGroupV2` 双向同步（未初始化直接展示 `BgmLoadingView` 防闪空态）。`HtmlParser.parseTimelineEvents` 经 22 份公开 HTML / 426 条动态校准，修复嵌套 `<span>` 截断、头像正则、`pic/crt|person|icon|user` 缩略图、个人页 `info_full` 操作者回填（`relation` 不互换）及 API `366561` 链接误分类；新增 `TimelineTargetItem[]` 与 `CapsuleTargetsGroup`，全量展示多角色/多小组/多好友实体与纯实体名（无动作前缀重复），`ForEach` key 加入数据与目标指纹保证刷新即重绘，双端接通 `BLOG_DETAIL`、`TOPIC_DETAIL`、`CHARACTER_DETAIL`、`PERSON_DETAIL`、`CATALOG_DETAIL`、`GROUP_DETAIL`、`SUBJECT_DETAIL` 与 `WEB_LOGIN`（`relation` 不可点）。

## 主界面刷新精简、横滑扩展与时光机布局
- **移除右上角刷新按钮**：移除 `Index.ets` 全部 5 个主 Tab 及二级 `ChannelPage.ets` 的右上角刷新按钮（统一使用既有 `BgmImmersiveRefresh` 下拉刷新）；更新 `WebLoginPage.ets` 副标题与提示文案以覆盖「时间胶囊好友动态」。
- **`进度 / 超展开 / 时光机` `Swiper` 横滑切换**：重构 `ProgressViewModel`（3 份 + 未登录本地态）、`RakuenViewModel`（5 份）、`TimelineViewModel`（5×5 份）为独立 `@ObservedV2` 状态对象并配请求序号防竞态与 `!initialized` 加载态，三页均接入 `Swiper` 双向联动；`Index.ets` `boundScrollers` 扩为 24 个统一驱动栏位隐显。
- **时光机固定头卡与同行筛选**：`TimelineTabView` 将 `buildProfileHeader()` 固定在 `Swiper` 上方；登录态下方单行左侧放置原生类别 `Select`（`动画/书籍/游戏/音乐/三次元`，双层沉浸材质），右侧放置 5 状态 `BgmNativeSegmentControl`（`CapsuleSegmentButtonV2`：`在看/想看/看过/搁置/抛弃`，避免 `ChipGroupV2` 在手机屏宽下裁切「抛弃」）。

## 设置页、数据层与测试
- `SettingsPage.ets` 默认动态类型改用 `BgmNativeChipBar`（`ChipGroupV2`，标签与控件分行）；`AppSettings.defaultCapsuleType` 增加白名单校验且仅冷启动 `ensureLoaded()` 生效。
- `BangumiModels.ets` / `HtmlParser.ets` / `BangumiRepository.ets`：新增 `PaginationInfo`、`SubjectReviewsPageData`、`SubjectTopicsFullData`、`TimelinePageData`、`TimelineActorHint`、`TimelineTargetItem`、`parsePaginationInfo`、`parseTimelinePage`、`isGuestTimelineHtml`、`isUserNotFoundHtml`、`fetchSubjectReviews`、`fetchSubjectBoardTopicsFull`、`fetchTimeline` 及 `RepoResponse.statusCode`。
- `BangumiUnit.test.ets`：新增 `paginationReviewsAndFullBoardTopicsParseCorrectly`、`capsuleCategoriesAndExtendedTimelineParserWork`、`selfTimelineGuestGuardsAndMultiTargetParsingWork`（总计 21/21 通过）。
