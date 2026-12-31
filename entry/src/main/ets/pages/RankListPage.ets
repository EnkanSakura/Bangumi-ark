import {
  BottomBuilderShowType,
  HdsNavDestination,
  HdsNavDestinationTitleMode,
  HideMode
} from '@kit.UIDesignKit';
import { FilterOption, RouteNames, SubjectTypeCode } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import { RankListRouteParam, SubjectDetailRouteParam, SubjectItem } from '../model/BangumiModels';
import { BangumiRepository, PagedResult, RepoResponse } from '../model/BangumiRepository';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { LongTakeTransitionManager } from '../utils/LongTakeTransition';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import {
  BgmErrorView,
  BgmImmersiveRefresh,
  BgmLoadingView,
  BgmNativeChipBar
} from '../views/components/CommonComponents';
import { SubjectRankRow } from '../views/components/SubjectCard';

@Builder
export function RankListPageBuilder() {
  RankListPage()
}

@ComponentV2
struct RankListPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();

  @Local selectedTypeCode: number = SubjectTypeCode.ANIME;
  @Local items: SubjectItem[] = [];
  @Local total: number = 0;
  @Local isLoading: boolean = false;
  @Local isRefreshing: boolean = false;
  @Local isLoadingMore: boolean = false;
  @Local errorMessage: string = '';

  private readonly categories: FilterOption[] = [
    new FilterOption('anime', '动画', SubjectTypeCode.ANIME),
    new FilterOption('book', '书籍', SubjectTypeCode.BOOK),
    new FilterOption('game', '游戏', SubjectTypeCode.GAME),
    new FilterOption('music', '音乐', SubjectTypeCode.MUSIC),
    new FilterOption('real', '三次元', SubjectTypeCode.REAL)
  ];

  private categoryLabels(): string[] {
    const out: string[] = [];
    for (let i: number = 0; i < this.categories.length; i++) {
      out.push(this.categories[i].label);
    }
    return out;
  }

  private selectedCategoryIdx(): number {
    for (let i: number = 0; i < this.categories.length; i++) {
      if (this.categories[i].code === this.selectedTypeCode) {
        return i;
      }
    }
    return 0;
  }

  private async loadData(reset: boolean, isRefresh: boolean = false): Promise<void> {
    const cacheKey: string = `rank_list_${this.selectedTypeCode}`;
    if (reset) {
      if (!isRefresh) {
        const cached: SubjectItem[] = await BangumiRepository.loadCachedSubjectsAsync(cacheKey);
        if (cached.length > 0) {
          this.items = cached;
        } else {
          this.isLoading = true;
        }
      }
      this.errorMessage = '';
    } else {
      if (this.isLoadingMore || (this.total > 0 && this.items.length >= this.total)) {
        return;
      }
      this.isLoadingMore = true;
    }
    const offset: number = reset ? 0 : this.items.length;
    const res: RepoResponse<PagedResult<SubjectItem>> = await BangumiRepository.fetchRankedSubjects(
      this.selectedTypeCode,
      20,
      offset
    );
    if (res.ok) {
      this.total = res.data.total;
      this.items = reset ? res.data.items : this.items.concat(res.data.items);
      if (reset && res.data.items.length > 0) {
        BangumiRepository.saveCachedJson<SubjectItem[]>(cacheKey, res.data.items);
      }
    } else if (this.items.length === 0) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
    this.isRefreshing = false;
    this.isLoadingMore = false;
  }

  private openSubject(s: SubjectItem, cardId: string): void {
    if (cardId.length > 0) {
      LongTakeTransitionManager.getInstance().captureCardRect(this.getUIContext(), cardId, DesignTokens.RADIUS_MD);
    }
    const param: SubjectDetailRouteParam = {
      subjectId: s.id,
      titleHint: s.nameCn.length > 0 ? s.nameCn : s.name,
      coverHint: s.coverUrl,
      sourceCardId: cardId
    };
    this.navPathStack.pushPathByName(RouteNames.SUBJECT_DETAIL, param);
  }

  private topBarHeight(): number {
    return ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, true);
  }

  private baseGridSidePadding(): number {
    const margin: number = DesignTokens.pageMargin(this.session.contentBreakpoint);
    const avail: number = this.session.contentWidthVp;
    if (avail > DesignTokens.CONTENT_MAX_WIDTH_GRID + margin * 2) {
      return Math.floor((avail - DesignTokens.CONTENT_MAX_WIDTH_GRID) / 2);
    }
    return margin;
  }

  private leftGridPadding(): number {
    return Math.max(this.baseGridSidePadding(), this.session.leftAvoidWidth);
  }

  private rightGridPadding(): number {
    return Math.max(this.baseGridSidePadding(), this.session.rightAvoidWidth);
  }

  @Builder
  private buildTopSpacer() {
    Column()
      .width('100%')
      .height(this.topBarHeight() + 4)
  }

  @Builder
  private buildLoadMoreFooter() {
    Column() {
      if (this.items.length > 0 && (this.isLoadingMore || this.items.length < this.total)) {
        if (this.isLoadingMore) {
          LoadingProgress()
            .width(22)
            .height(22)
            .color(this.session.accentColor())
            .margin({ top: 12, bottom: 16 })
        } else {
          Button('加载更多条目', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .height(36)
            .fontSize(13)
            .padding({ left: 20, right: 20 })
            .margin({ top: 10, bottom: 16 })
            .onClick(() => {
              this.loadData(false, false);
            })
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  private buildCategoryBar() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        BgmNativeChipBar({
          labels: this.categoryLabels(),
          selectedIndex: this.selectedCategoryIdx(),
          inTitleBar: true,
          verticalPadding: 6,
          onSelectIndex: (idx: number) => {
            if (idx >= 0 && idx < this.categories.length) {
              this.selectedTypeCode = this.categories[idx].code;
              this.loadData(true, false);
            }
          }
        })
      }
      .width('100%')
      .height(48)
      .justifyContent(FlexAlign.Center)
    }
    .width('100%')
    .height('100%')
    .clip(true)
  }

  build() {
    HdsNavDestination() {
      BgmImmersiveRefresh({
        refreshing: this.isRefreshing,
        topOffset: this.topBarHeight(),
        onRefresh: () => {
          this.isRefreshing = true;
          this.loadData(true, true);
        }
      }) {
        List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
          ListItemGroup({
            header: this.buildTopSpacer(),
            footer: this.buildLoadMoreFooter(),
            space: this.session.settings.listSpace()
          }) {
            if (this.isLoading && this.items.length === 0) {
              ListItem() {
                BgmLoadingView({ message: '加载 Bangumi 高分排行榜…' })
              }
            } else if (this.errorMessage.length > 0 && this.items.length === 0) {
              ListItem() {
                BgmErrorView({
                  message: this.errorMessage,
                  onRetry: () => {
                    this.loadData(true, false);
                  }
                })
              }
            } else {
              ForEach(this.items, (item: SubjectItem, idx: number) => {
                ListItem() {
                  SubjectRankRow({
                    subject: item,
                    displayOrder: idx + 1,
                    cardIdPrefix: 'rankpg',
                    onTapSubject: (s: SubjectItem, cardId: string) => {
                      this.openSubject(s, cardId);
                    }
                  })
                }
              }, (item: SubjectItem) => `rpg_${this.selectedTypeCode}_${item.id}`)
            }
          }
        }
        .lanes(this.items.length > 0 && this.session.isContentWide() ? 2 : 1, 12)
        .clip(false)
        .padding({ left: this.leftGridPadding(), right: this.rightGridPadding() })
        .contentEndOffset(DesignTokens.pageContentEndOffset(this.session.bottomAvoidHeight))
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
        .onReachEnd(() => {
          this.loadData(false, false);
        })
        .width('100%')
        .height('100%')
      }
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: false,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: '排行榜',
          subTitle: this.total > 0 ? `共 ${this.total} 条目` : 'Bangumi 全站评分排行'
        },
        bottomBuilder: {
          builder: (): void => this.buildCategoryBar(),
          height: 48,
          showType: BottomBuilderShowType.DIRECTLY_SHOW
        }
      }
    })
    .dynamicHideTitleBar({
      hideTitleArea: this.session.settings.autoHideBarsOnScroll,
      hideBottomBuilder: this.session.settings.autoHideBarsOnScroll,
      hideStatusBar: false,
      mode: HideMode.SCROLL_UP,
      hideOffset: 0,
      hideRatio: 1.0
    })
    .bindToScrollable([this.scroller])
    .withTheme({ enableThemeColorMode: true })
    .backgroundColor($r('app.color.bg_canvas'))
    .onReady((ctx: NavDestinationContext) => {
      this.navPathStack = ctx.pathStack;
      const p: RankListRouteParam | null | undefined = ctx.pathInfo.param as RankListRouteParam | null | undefined;
      this.selectedTypeCode = p !== null && p !== undefined && p.initialTypeCode !== undefined
        ? p.initialTypeCode
        : this.session.settings.defaultRankSubjectType;
      this.loadData(true, false);
    })
  }
}
