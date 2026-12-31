import {
  BottomBuilderShowType,
  HdsNavDestination,
  HdsNavDestinationTitleMode,
  HideMode
} from '@kit.UIDesignKit';
import { RouteNames } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import { SubjectDetailRouteParam, YearbookItem, YearbookSection } from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { LongTakeTransitionManager } from '../utils/LongTakeTransition';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { BgmNetworkImage } from '../views/components/BgmNetworkImage';
import {
  BgmEmptyView,
  BgmErrorView,
  BgmImmersiveRefresh,
  BgmLoadingView,
  BgmNativeChipBar
} from '../views/components/CommonComponents';

@Builder
export function YearbookPageBuilder() {
  YearbookPage()
}

@ComponentV2
struct YearbookPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();

  @Local selectedYear: number = 2025;
  @Local sections: YearbookSection[] = [];
  @Local isLoading: boolean = false;
  @Local isRefreshing: boolean = false;
  @Local errorMessage: string = '';

  private readonly years: number[] = [2025, 2024, 2023, 2022, 2021];

  private yearLabels(): string[] {
    return ['2025 年鉴', '2024 年鉴', '2023 年鉴', '2022 年鉴', '2021 年鉴'];
  }

  private async loadData(isRefresh: boolean = false): Promise<void> {
    const cacheKey: string = `yearbook_${this.selectedYear}`;
    if (!isRefresh) {
      const cached: YearbookSection[] | null = await BangumiRepository.loadCachedJsonAsync<YearbookSection[]>(cacheKey);
      if (cached !== null && cached.length > 0) {
        this.sections = cached;
      } else {
        this.isLoading = true;
      }
    }
    this.errorMessage = '';
    const res: RepoResponse<YearbookSection[]> = await BangumiRepository.fetchYearbook(this.selectedYear);
    if (res.ok) {
      this.sections = res.data;
    } else if (this.sections.length === 0) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
    this.isRefreshing = false;
  }

  private openSubject(item: YearbookItem, cardId: string): void {
    if (cardId.length > 0) {
      LongTakeTransitionManager.getInstance().captureCardRect(this.getUIContext(), cardId, DesignTokens.RADIUS_SM);
    }
    const param: SubjectDetailRouteParam = {
      subjectId: item.subjectId,
      titleHint: item.title,
      coverHint: item.coverUrl,
      sourceCardId: cardId
    };
    this.navPathStack.pushPathByName(RouteNames.SUBJECT_DETAIL, param);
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
  private buildYearBar() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        BgmNativeChipBar({
          labels: this.yearLabels(),
          selectedIndex: Math.max(0, this.years.indexOf(this.selectedYear)),
          inTitleBar: true,
          verticalPadding: 6,
          onSelectIndex: (idx: number) => {
            if (idx >= 0 && idx < this.years.length) {
              this.selectedYear = this.years[idx];
              this.loadData(false);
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
        topOffset: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, true),
        onRefresh: () => {
          this.isRefreshing = true;
          this.loadData(true);
        }
      }) {
        List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
          ListItem() {
            Column()
              .width('100%')
              .height(Math.max(0, ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, true) + 4 - this.session.settings.listSpace()))
          }

          if (this.isLoading && this.sections.length === 0) {
            ListItem() {
              BgmLoadingView({ message: `加载 Bangumi ${this.selectedYear} 年鉴…` })
            }
          } else if (this.errorMessage.length > 0 && this.sections.length === 0) {
            ListItem() {
              BgmErrorView({
                message: this.errorMessage,
                onRetry: () => {
                  this.loadData(false);
                }
              })
            }
          } else if (this.sections.length === 0) {
            ListItem() {
              BgmEmptyView({ title: '暂无该年份年鉴数据', subtitle: '可切换其他年份查看' })
            }
          } else {
            ForEach(this.sections, (sec: YearbookSection, sIdx: number) => {
              ListItem() {
                Column({ space: 6 }) {
                  Row({ space: 8 }) {
                    Text(sec.title)
                      .fontSize(17)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                    if (sec.subtitle.length > 0) {
                      Text(sec.subtitle)
                        .fontSize(11)
                        .fontColor($r('app.color.text_tertiary'))
                    }
                    Blank()
                  }
                  .width('100%')
                  .padding({ left: this.leftGridPadding(), right: this.rightGridPadding(), top: 4, bottom: 2 })
                  .alignItems(VerticalAlign.Bottom)

                  List({ space: 10 }) {
                    ForEach(sec.items, (item: YearbookItem) => {
                      ListItem() {
                        Column({ space: 5 }) {
                          Stack({ alignContent: Alignment.TopStart }) {
                            BgmNetworkImage({
                              imgUrl: item.coverUrl,
                              imgWidth: 106,
                              imgHeight: 142,
                              imgRadius: DesignTokens.RADIUS_SM,
                              fallbackIcon: $r('sys.symbol.picture'),
                              fallbackIconSize: 20
                            })
                            if (item.rankText.length > 0) {
                              Text(item.rankText)
                                .fontSize(10)
                                .fontWeight(FontWeight.Bold)
                                .fontColor(Color.White)
                                .backgroundColor('#BB222024')
                                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                                .borderRadius({ topLeft: DesignTokens.RADIUS_SM, bottomRight: 6 })
                            }
                          }
                          Text(item.title)
                            .fontSize(12)
                            .fontWeight(FontWeight.Medium)
                            .fontColor($r('app.color.text_primary'))
                            .maxLines(2)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                            .lineHeight(16)
                            .width(106)
                        }
                        .width(106)
                        .alignItems(HorizontalAlign.Start)
                        .id(`yb_${sIdx}_${item.subjectId}`)
                        .onClick(() => {
                          this.openSubject(item, `yb_${sIdx}_${item.subjectId}`);
                        })
                      }
                    }, (item: YearbookItem) => `ybi_${sIdx}_${item.subjectId}`)
                  }
                  .listDirection(Axis.Horizontal)
                  .scrollBar(BarState.Off)
                  .edgeEffect(EdgeEffect.Spring)
                  .contentStartOffset(this.leftGridPadding())
                  .contentEndOffset(this.rightGridPadding())
                  .width('100%')
                  .height(190)
                }
                .width('100%')
                .padding({ top: 4, bottom: 8 })
              }
            }, (sec: YearbookSection, sIdx: number) => `ybs_${this.selectedYear}_${sIdx}_${sec.title}`)
          }
        }
        .width('100%')
        .height('100%')
        .clip(false)
        .contentEndOffset(DesignTokens.pageContentEndOffset(this.session.bottomAvoidHeight))
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      }
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: false,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: '年鉴',
          subTitle: `Bangumi ${this.selectedYear} 年度榜单`
        },
        bottomBuilder: {
          builder: (): void => this.buildYearBar(),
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
      this.loadData(false);
    })
  }
}
