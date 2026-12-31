import {
  BottomBuilderShowType,
  HdsNavDestination,
  HdsNavDestinationTitleMode,
  HideMode
} from '@kit.UIDesignKit';
import { RouteNames } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import { CatalogDetailRouteParam, CatalogItem } from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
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
export function CatalogListPageBuilder() {
  CatalogListPage()
}

@ComponentV2
struct CatalogListPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();

  @Local orderBy: string = 'collect';
  @Local items: CatalogItem[] = [];
  @Local isLoading: boolean = false;
  @Local isRefreshing: boolean = false;
  @Local errorMessage: string = '';

  private readonly sortLabels: string[] = ['按热门程度', '按创建日期'];
  private readonly sortKeys: string[] = ['collect', 'recent'];

  private async loadData(isRefresh: boolean = false): Promise<void> {
    const cacheKey: string = `catalog_list_${this.orderBy}`;
    if (!isRefresh) {
      const cached: CatalogItem[] | null = await BangumiRepository.loadCachedJsonAsync<CatalogItem[]>(cacheKey);
      if (cached !== null && cached.length > 0) {
        this.items = cached;
      } else {
        this.isLoading = true;
      }
    }
    this.errorMessage = '';
    const res: RepoResponse<CatalogItem[]> = await BangumiRepository.fetchCatalogList(this.orderBy);
    if (res.ok) {
      this.items = res.data;
      if (res.data.length > 0) {
        BangumiRepository.saveCachedJson<CatalogItem[]>(cacheKey, res.data);
      }
    } else if (this.items.length === 0) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
    this.isRefreshing = false;
  }

  private openCatalogDetail(cat: CatalogItem): void {
    const param: CatalogDetailRouteParam = {
      catalogId: cat.id,
      titleHint: cat.title,
      authorHint: cat.authorName,
      webUrl: cat.webUrl
    };
    this.navPathStack.pushPathByName(RouteNames.CATALOG_DETAIL, param);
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
  private buildSortBar() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        BgmNativeChipBar({
          labels: this.sortLabels,
          selectedIndex: Math.max(0, this.sortKeys.indexOf(this.orderBy)),
          inTitleBar: true,
          verticalPadding: 6,
          onSelectIndex: (idx: number) => {
            if (idx >= 0 && idx < this.sortKeys.length) {
              this.orderBy = this.sortKeys[idx];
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
        topOffset: this.topBarHeight(),
        onRefresh: () => {
          this.isRefreshing = true;
          this.loadData(true);
        }
      }) {
        List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
          ListItemGroup({ header: this.buildTopSpacer(), space: this.session.settings.listSpace() }) {
            if (this.isLoading && this.items.length === 0) {
              ListItem() {
                BgmLoadingView({ message: '加载 Bangumi 精选目录…' })
              }
            } else if (this.errorMessage.length > 0 && this.items.length === 0) {
              ListItem() {
                BgmErrorView({
                  message: this.errorMessage,
                  onRetry: () => {
                    this.loadData(false);
                  }
                })
              }
            } else if (this.items.length === 0) {
              ListItem() {
                BgmEmptyView({ title: '暂无目录', subtitle: '下拉刷新重试' })
              }
            } else {
              ForEach(this.items, (cat: CatalogItem) => {
                ListItem() {
                  Row({ space: 12 }) {
                    BgmNetworkImage({
                      imgUrl: cat.authorAvatar,
                      imgWidth: 42,
                      imgHeight: 42,
                      imgRadius: 21,
                      fallbackIcon: $r('sys.symbol.folder'),
                      fallbackIconSize: 20
                    })

                    Column({ space: 5 }) {
                      Text(cat.title)
                        .fontSize(this.session.settings.scaledFont(15))
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.text_primary'))
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      Row({ space: 8 }) {
                        if (cat.authorName.length > 0) {
                          Text(cat.authorName)
                            .fontSize(12)
                            .fontColor(this.session.accentStrongColor())
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                            .layoutWeight(1)
                        }
                        if (cat.createdAt.length > 0) {
                          Text(cat.createdAt)
                            .fontSize(11)
                            .fontColor($r('app.color.text_tertiary'))
                            .maxLines(1)
                            .flexShrink(0)
                        }
                      }
                      .width('100%')
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    if (cat.itemCount > 0) {
                      Text(`${cat.itemCount} 条目`)
                        .fontSize(11)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.session.accentStrongColor())
                        .backgroundColor(this.session.accentSoftColor())
                        .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                        .borderRadius(DesignTokens.RADIUS_PILL)
                        .flexShrink(0)
                    }
                  }
                  .width('100%')
                  .padding(this.session.settings.cardPadding())
                  .backgroundColor($r('app.color.bg_surface'))
                  .borderRadius(DesignTokens.RADIUS_MD)
                  .onClick(() => {
                    this.openCatalogDetail(cat);
                  })
                }
              }, (cat: CatalogItem) => `cat_${cat.id}`)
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
      }
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: false,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: '目录',
          subTitle: '社区玩家整理精选条目单'
        },
        bottomBuilder: {
          builder: (): void => this.buildSortBar(),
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
