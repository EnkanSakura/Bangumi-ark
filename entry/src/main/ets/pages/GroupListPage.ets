import { HdsNavDestination, HdsNavDestinationTitleMode, HideMode } from '@kit.UIDesignKit';
import { RouteNames } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import { GroupDetailRouteParam, GroupItem } from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { BgmNetworkImage } from '../views/components/BgmNetworkImage';
import {
  BgmEmptyView,
  BgmErrorView,
  BgmImmersiveRefresh,
  BgmLoadingView
} from '../views/components/CommonComponents';

@Builder
export function GroupListPageBuilder() {
  GroupListPage()
}

@ComponentV2
struct GroupListPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();

  @Local groups: GroupItem[] = [];
  @Local isLoading: boolean = false;
  @Local isRefreshing: boolean = false;
  @Local errorMessage: string = '';

  private async loadData(isRefresh: boolean = false): Promise<void> {
    const cacheKey: string = 'group_list_discover';
    if (!isRefresh) {
      const cached: GroupItem[] | null = await BangumiRepository.loadCachedJsonAsync<GroupItem[]>(cacheKey);
      if (cached !== null && cached.length > 0) {
        this.groups = cached;
      } else {
        this.isLoading = true;
      }
    }
    this.errorMessage = '';
    const res: RepoResponse<GroupItem[]> = await BangumiRepository.fetchGroupList();
    if (res.ok) {
      this.groups = res.data;
      if (res.data.length > 0) {
        BangumiRepository.saveCachedJson<GroupItem[]>(cacheKey, res.data);
      }
    } else if (this.groups.length === 0) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
    this.isRefreshing = false;
  }

  private openGroupDetail(g: GroupItem): void {
    const param: GroupDetailRouteParam = {
      groupSlug: g.slug,
      nameHint: g.name,
      iconHint: g.iconUrl,
      memberHint: g.memberText,
      webUrl: g.webUrl
    };
    this.navPathStack.pushPathByName(RouteNames.GROUP_DETAIL, param);
  }

  private gridColumns(): number {
    if (this.session.isContentLarge()) {
      return 4;
    }
    if (this.session.isContentWide()) {
      return 3;
    }
    return 2;
  }

  private topBarHeight(): number {
    return ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, false);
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
            if (this.isLoading && this.groups.length === 0) {
              ListItem() {
                BgmLoadingView({ message: '加载 Bangumi 热门小组…' })
              }
            } else if (this.errorMessage.length > 0 && this.groups.length === 0) {
              ListItem() {
                BgmErrorView({
                  message: this.errorMessage,
                  onRetry: () => {
                    this.loadData(false);
                  }
                })
              }
            } else if (this.groups.length === 0) {
              ListItem() {
                BgmEmptyView({ title: '暂无小组数据', subtitle: '下拉刷新重试' })
              }
            } else {
              ForEach(this.groups, (g: GroupItem) => {
                ListItem() {
                  Row({ space: 10 }) {
                    BgmNetworkImage({
                      imgUrl: g.iconUrl,
                      imgWidth: 46,
                      imgHeight: 46,
                      imgRadius: 10,
                      fallbackIcon: $r('sys.symbol.person_2'),
                      fallbackIconSize: 20
                    })

                    Column({ space: 3 }) {
                      Text(g.name)
                        .fontSize(13)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.text_primary'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      if (g.memberText.length > 0) {
                        Text(g.memberText)
                          .fontSize(11)
                          .fontColor($r('app.color.text_tertiary'))
                          .maxLines(1)
                      }
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)
                  }
                  .width('100%')
                  .padding(12)
                  .backgroundColor($r('app.color.bg_surface'))
                  .borderRadius(DesignTokens.RADIUS_MD)
                  .onClick(() => {
                    this.openGroupDetail(g);
                  })
                }
              }, (g: GroupItem) => `grp_${g.slug}`)
            }
          }
        }
        .lanes(this.groups.length > 0 ? this.gridColumns() : 1, 10)
        .width('100%')
        .height('100%')
        .clip(false)
        .padding({ left: this.leftGridPadding(), right: this.rightGridPadding() })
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
          mainTitle: '小组',
          subTitle: 'Bangumi 热门兴趣小组'
        }
      }
    })
    .dynamicHideTitleBar({
      hideTitleArea: this.session.settings.autoHideBarsOnScroll,
      hideBottomBuilder: false,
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
