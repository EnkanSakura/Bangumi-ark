import {
  BottomBuilderShowType,
  HdsNavDestination,
  HdsNavDestinationTitleMode,
  HideMode
} from '@kit.UIDesignKit';
import { ChannelMeta, RouteNames } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import { BlogDetailRouteParam, BlogListRouteParam, ChannelBlogItem } from '../model/BangumiModels';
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
export function BlogListPageBuilder() {
  BlogListPage()
}

@ComponentV2
struct BlogListPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();

  @Local channelSlug: string = 'anime';
  @Local items: ChannelBlogItem[] = [];
  @Local isLoading: boolean = false;
  @Local isRefreshing: boolean = false;
  @Local errorMessage: string = '';

  private readonly slugs: string[] = ChannelMeta.ALL_SLUGS;
  private readonly slugLabels: string[] = ['动画', '书籍', '游戏', '音乐', '三次元'];

  private async loadData(isRefresh: boolean = false): Promise<void> {
    const cacheKey: string = `blog_list_${this.channelSlug}`;
    if (!isRefresh) {
      const cached: ChannelBlogItem[] | null = await BangumiRepository.loadCachedJsonAsync<ChannelBlogItem[]>(cacheKey);
      if (cached !== null && cached.length > 0) {
        this.items = cached;
      } else {
        this.isLoading = true;
      }
    }
    this.errorMessage = '';
    const res: RepoResponse<ChannelBlogItem[]> = await BangumiRepository.fetchBlogList(this.channelSlug);
    if (res.ok) {
      this.items = res.data;
      if (res.data.length > 0) {
        BangumiRepository.saveCachedJson<ChannelBlogItem[]>(cacheKey, res.data);
      }
    } else if (this.items.length === 0) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
    this.isRefreshing = false;
  }

  private openBlogDetail(blog: ChannelBlogItem): void {
    const param: BlogDetailRouteParam = {
      blogId: blog.id,
      titleHint: blog.title,
      authorHint: blog.authorName,
      subjectIdHint: blog.subjectId,
      subjectTitleHint: blog.subjectTitle,
      webUrl: blog.webUrl
    };
    this.navPathStack.pushPathByName(RouteNames.BLOG_DETAIL, param);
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
  private buildChannelBar() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        BgmNativeChipBar({
          labels: this.slugLabels,
          selectedIndex: Math.max(0, this.slugs.indexOf(this.channelSlug)),
          inTitleBar: true,
          verticalPadding: 6,
          onSelectIndex: (idx: number) => {
            if (idx >= 0 && idx < this.slugs.length) {
              this.channelSlug = this.slugs[idx];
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
                BgmLoadingView({ message: '加载最新评论日志…' })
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
                BgmEmptyView({ title: '暂无日志', subtitle: '下拉刷新重试' })
              }
            } else {
              ForEach(this.items, (blog: ChannelBlogItem) => {
                ListItem() {
                  Row({ space: 12 }) {
                    if (blog.coverUrl.length > 0) {
                      BgmNetworkImage({
                        imgUrl: blog.coverUrl,
                        imgWidth: 66,
                        imgHeight: 90,
                        imgRadius: DesignTokens.RADIUS_XS,
                        fallbackIcon: $r('sys.symbol.doc_text'),
                        fallbackIconSize: 20
                      })
                    }
                    Column({ space: 6 }) {
                      Text(blog.title)
                        .fontSize(this.session.settings.scaledFont(15))
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.text_primary'))
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      if (blog.summary.length > 0) {
                        Text(blog.summary)
                          .fontSize(12)
                          .fontColor($r('app.color.text_secondary'))
                          .maxLines(3)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .lineHeight(18)
                      }
                      Row({ space: 6 }) {
                        if (blog.authorName.length > 0) {
                          Text(blog.authorName)
                            .fontSize(11)
                            .fontColor(this.session.accentStrongColor())
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                            .constraintSize({ maxWidth: this.session.isContentWide() ? 130 : 100 })
                        }
                        if (blog.subjectTitle.length > 0) {
                          Text(`· ${blog.subjectTitle}`)
                            .fontSize(11)
                            .fontColor($r('app.color.bgm_blue'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                            .layoutWeight(1)
                        } else {
                          Blank()
                        }
                        if (blog.replyText.length > 0) {
                          Text(blog.replyText)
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
                  }
                  .width('100%')
                  .padding(this.session.settings.cardPadding())
                  .backgroundColor($r('app.color.bg_surface'))
                  .borderRadius(DesignTokens.RADIUS_MD)
                  .onClick(() => {
                    this.openBlogDetail(blog);
                  })
                }
              }, (blog: ChannelBlogItem) => `blg_${blog.id}`)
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
          mainTitle: '日志',
          subTitle: `${ChannelMeta.slugToLabel(this.channelSlug)}评论长文`
        },
        bottomBuilder: {
          builder: (): void => this.buildChannelBar(),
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
      const p: BlogListRouteParam | null | undefined = ctx.pathInfo.param as BlogListRouteParam | null | undefined;
      if (p !== null && p !== undefined && p.channelSlug !== undefined && ChannelMeta.isValidSlug(p.channelSlug)) {
        this.channelSlug = p.channelSlug;
      }
      this.loadData(false);
    })
  }
}
