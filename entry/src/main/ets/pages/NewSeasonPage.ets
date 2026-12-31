import {
  BottomBuilderShowType,
  HdsNavDestination,
  HdsNavDestinationTitleMode,
  HideMode
} from '@kit.UIDesignKit';
import { RouteNames, SubjectTypeCode } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import { SubjectDetailRouteParam, SubjectItem } from '../model/BangumiModels';
import { BangumiRepository, PagedResult, RepoResponse } from '../model/BangumiRepository';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { LongTakeTransitionManager } from '../utils/LongTakeTransition';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import {
  BgmEmptyView,
  BgmErrorView,
  BgmImmersiveRefresh,
  BgmLoadingView,
  BgmNativeChipBar
} from '../views/components/CommonComponents';
import { SubjectRankRow } from '../views/components/SubjectCard';

@Builder
export function NewSeasonPageBuilder() {
  NewSeasonPage()
}

@ComponentV2
struct NewSeasonPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();

  @Local selectedYear: number = 2026;
  @Local selectedMonth: number = 10;
  @Local selectedSort: string = 'heat';
  @Local items: SubjectItem[] = [];
  @Local total: number = 0;
  @Local isLoading: boolean = false;
  @Local isRefreshing: boolean = false;
  @Local isLoadingMore: boolean = false;
  @Local errorMessage: string = '';

  private readonly years: number[] = [2026, 2025, 2024, 2023, 2022];
  private readonly months: number[] = [1, 4, 7, 10];
  private readonly sortKeys: string[] = ['heat', 'rank', 'score'];
  private readonly sortLabels: string[] = ['按热度', '按排名', '按评分'];

  aboutToAppear(): void {
    const now: Date = new Date();
    const y: number = now.getFullYear();
    this.selectedYear = y >= 2022 && y <= 2026 ? y : 2026;
    const m: number = now.getMonth() + 1;
    if (m >= 10) {
      this.selectedMonth = 10;
    } else if (m >= 7) {
      this.selectedMonth = 7;
    } else if (m >= 4) {
      this.selectedMonth = 4;
    } else {
      this.selectedMonth = 1;
    }
  }

  private yearLabels(): string[] {
    return ['2026年', '2025年', '2024年', '2023年', '2022年'];
  }

  private monthLabels(): string[] {
    return ['1月新番', '4月新番', '7月新番', '10月新番'];
  }

  private async loadData(reset: boolean, isRefresh: boolean = false): Promise<void> {
    const cacheKey: string = `new_season_${this.selectedYear}_${this.selectedMonth}_${this.selectedSort}`;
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
    const res: RepoResponse<PagedResult<SubjectItem>> = await BangumiRepository.fetchNewSeasonSubjects(
      this.selectedYear,
      this.selectedMonth,
      SubjectTypeCode.ANIME,
      this.selectedSort,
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
  private buildSeasonHeader() {
    Column() {
      Column()
        .width('100%')
        .height(this.topBarHeight() + 4)

      Column() {
        Column({ space: 4 }) {
          BgmNativeChipBar({
            labels: this.yearLabels(),
            selectedIndex: Math.max(0, this.years.indexOf(this.selectedYear)),
            inTitleBar: false,
            horizontalSpace: 0,
            verticalPadding: 3,
            onSelectIndex: (idx: number) => {
              if (idx >= 0 && idx < this.years.length) {
                this.selectedYear = this.years[idx];
                this.loadData(true, false);
              }
            }
          })
          BgmNativeChipBar({
            labels: this.sortLabels,
            selectedIndex: Math.max(0, this.sortKeys.indexOf(this.selectedSort)),
            inTitleBar: false,
            horizontalSpace: 0,
            verticalPadding: 3,
            onSelectIndex: (idx: number) => {
              if (idx >= 0 && idx < this.sortKeys.length) {
                this.selectedSort = this.sortKeys[idx];
                this.loadData(true, false);
              }
            }
          })
        }
        .width('100%')
        .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_SETTINGS })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .padding({ bottom: this.session.settings.listSpace() })
    }
    .width('100%')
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
          Button('加载更多新番', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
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
  private buildMonthBar() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        BgmNativeChipBar({
          labels: this.monthLabels(),
          selectedIndex: Math.max(0, this.months.indexOf(this.selectedMonth)),
          inTitleBar: true,
          verticalPadding: 6,
          onSelectIndex: (idx: number) => {
            if (idx >= 0 && idx < this.months.length) {
              this.selectedMonth = this.months[idx];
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
            header: this.buildSeasonHeader(),
            footer: this.buildLoadMoreFooter(),
            space: this.session.settings.listSpace()
          }) {
            if (this.isLoading && this.items.length === 0) {
              ListItem() {
                BgmLoadingView({ message: `加载 ${this.selectedYear} 年 ${this.selectedMonth} 月新番…` })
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
            } else if (this.items.length === 0) {
              ListItem() {
                BgmEmptyView({
                  title: '该季度暂无动画条目',
                  subtitle: '可尝试切换其他年份或季度'
                })
              }
            } else {
              ForEach(this.items, (item: SubjectItem, idx: number) => {
                ListItem() {
                  SubjectRankRow({
                    subject: item,
                    displayOrder: idx + 1,
                    cardIdPrefix: 'ns',
                    onTapSubject: (s: SubjectItem, cardId: string) => {
                      this.openSubject(s, cardId);
                    }
                  })
                }
              }, (item: SubjectItem) => `ns_${this.selectedYear}_${this.selectedMonth}_${item.id}`)
            }
          }
        }
        .lanes(this.items.length > 0 && this.session.isContentWide() ? 2 : 1, 12)
        .width('100%')
        .height('100%')
        .padding({ left: this.leftGridPadding(), right: this.rightGridPadding() })
        .clip(false)
        .contentEndOffset(DesignTokens.pageContentEndOffset(this.session.bottomAvoidHeight))
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
        .onReachEnd(() => {
          this.loadData(false, false);
        })
      }
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: false,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: '新番索引',
          subTitle: `${this.selectedYear}年${this.selectedMonth}月 · 共 ${this.total} 部`
        },
        bottomBuilder: {
          builder: (): void => this.buildMonthBar(),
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
      this.loadData(true, false);
    })
  }
}
