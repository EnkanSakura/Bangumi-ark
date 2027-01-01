import { HdsNavDestination, HdsNavDestinationTitleMode } from '@kit.UIDesignKit';
import { DesignTokens } from '../common/DesignTokens';
import { TopicDetailRouteParam, TopicReplyItem } from '../model/BangumiModels';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { openRichLink } from '../utils/RichLinkNavigator';
import { TimeFormatHelper } from '../utils/TimeFormatHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { TopicDetailViewModel } from '../viewmodel/TopicDetailViewModel';
import { BgmEmptyView, BgmErrorView, BgmSectionLoading } from '../views/components/CommonComponents';
import { BgmNetworkImage } from '../views/components/BgmNetworkImage';
import { BgmReactionsBar, BgmRichContentView } from '../views/components/BgmRichContentView';
import { ImageViewer, ImageViewerItem } from '../views/components/ImageViewer';

@Builder
export function TopicDetailPageBuilder() {
  TopicDetailPage()
}

@ComponentV2
struct TopicDetailPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();
  private vm: TopicDetailViewModel = new TopicDetailViewModel();
  @Local showImageViewer: boolean = false;
  @Local viewerImages: ImageViewerItem[] = [];
  @Local viewerInitialIndex: number = 0;

  @Builder
  private buildImageViewerModal() {
    ImageViewer({
      images: this.viewerImages,
      initialIndex: this.viewerInitialIndex,
      onClose: () => {
        this.showImageViewer = false;
      }
    })
  }

  private openViewer(items: ImageViewerItem[], index: number): void {
    if (items.length === 0) {
      return;
    }
    this.viewerImages = items;
    this.viewerInitialIndex = index;
    this.showImageViewer = true;
  }

  private hasMainContent(): boolean {
    return this.vm.detail.content.length > 0 || (this.vm.detail.contentHtml ?? '').length > 0;
  }

  private baseReaderSidePadding(): number {
    const margin: number = DesignTokens.pageMargin(this.session.contentBreakpoint);
    const avail: number = this.session.contentWidthVp;
    if (avail > DesignTokens.CONTENT_MAX_WIDTH_READ + margin * 2) {
      return Math.floor((avail - DesignTokens.CONTENT_MAX_WIDTH_READ) / 2);
    }
    return margin;
  }

  private leftReaderPadding(): number {
    return Math.max(this.baseReaderSidePadding(), this.session.leftAvoidWidth);
  }

  private rightReaderPadding(): number {
    return Math.max(this.baseReaderSidePadding(), this.session.rightAvoidWidth);
  }

  @Builder
  private buildMainPostCard() {
    Column({ space: 12 }) {
      Text(this.vm.detail.title)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .lineHeight(25)

      Row({ space: 10 }) {
        BgmNetworkImage({
          imgUrl: this.vm.detail.authorAvatar,
          imgWidth: 36,
          imgHeight: 36,
          imgRadius: 18,
          fallbackIcon: $r('sys.symbol.person_fill'),
          fallbackIconSize: 16
        })

        Column({ space: 2 }) {
          Text(this.vm.detail.authorName.length > 0 ? this.vm.detail.authorName : '楼主')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text(this.vm.detail.createdAt.length > 0
            ? `#1 · ${TimeFormatHelper.formatDisplayTime(this.vm.detail.createdAt, this.session.settings.timeDisplayMode)}`
            : '#1 楼主')
            .fontSize(11)
            .fontColor($r('app.color.text_tertiary'))
        }
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')

      if (this.vm.isLoading && !this.hasMainContent()) {
        BgmSectionLoading({ message: '加载话题正文…', minHeight: 72 })
      } else if (this.hasMainContent()) {
        BgmRichContentView({
          contentHtml: this.vm.detail.contentHtml ?? '',
          fallbackText: this.vm.detail.content,
          baseFontSize: this.session.settings.scaledReaderFont(14),
          lineHeightRatio: 1.6,
          textColor: $r('app.color.text_primary'),
          onOpenLink: (url: string) => {
            openRichLink(url, this.navPathStack, this.session);
          },
          onOpenImages: (items: ImageViewerItem[], idx: number) => {
            this.openViewer(items, idx);
          }
        })
      } else {
        Text(`（该话题主楼无正文或需在 ${this.session.settings.siteDomain} 网页端登录后查看完整内容）`)
          .fontSize(13)
          .fontColor($r('app.color.text_tertiary'))
      }

      if ((this.vm.detail.reactions ?? []).length > 0) {
        BgmReactionsBar({ reactions: this.vm.detail.reactions ?? [] })
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private buildReplyRow(reply: TopicReplyItem) {
    Row({ space: 10 }) {
      BgmNetworkImage({
        imgUrl: reply.avatarUrl,
        imgWidth: reply.isSubReply ? 26 : 34,
        imgHeight: reply.isSubReply ? 26 : 34,
        imgRadius: reply.isSubReply ? 13 : 17,
        fallbackIcon: $r('sys.symbol.person_fill'),
        fallbackIconSize: reply.isSubReply ? 12 : 15
      })

      Column({ space: 6 }) {
        Row() {
          Text(reply.authorName.length > 0 ? reply.authorName : '匿名用户')
            .fontSize(this.session.settings.scaledFont(reply.isSubReply ? 12 : 13))
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)

          Text(`${reply.floorText}${reply.timeText.length > 0 ? ` · ${TimeFormatHelper.formatDisplayTime(reply.timeText, this.session.settings.timeDisplayMode)}` : ''}`)
            .fontSize(11)
            .fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')

        BgmRichContentView({
          contentHtml: reply.contentHtml ?? '',
          fallbackText: reply.content,
          baseFontSize: this.session.settings.scaledReaderFont(reply.isSubReply ? 13 : 14),
          lineHeightRatio: 1.55,
          textColor: $r('app.color.text_secondary'),
          onOpenLink: (url: string) => {
            openRichLink(url, this.navPathStack, this.session);
          },
          onOpenImages: (items: ImageViewerItem[], idx: number) => {
            this.openViewer(items, idx);
          }
        })

        if ((reply.reactions ?? []).length > 0) {
          BgmReactionsBar({ reactions: reply.reactions ?? [] })
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({
      left: reply.isSubReply ? 26 : 14,
      right: 14,
      top: reply.isSubReply ? 10 : 14,
      bottom: reply.isSubReply ? 10 : 14
    })
    .backgroundColor(reply.isSubReply ? $r('app.color.bg_surface_muted') : $r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
    .alignItems(VerticalAlign.Top)
  }

  build() {
    HdsNavDestination() {
      Column() {
        List({ space: 10, scroller: this.scroller }) {
          ListItem() {
            this.buildMainPostCard()
          }

          ListItem() {
            Row() {
              Text('讨论回复')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Blank()
              Text(`${this.vm.detail.replies.length} 楼`)
                .fontSize(12)
                .fontColor(this.session.accentStrongColor())
            }
            .width('100%')
            .padding({ top: 6, bottom: 2 })
          }

          if (this.vm.isLoading && this.vm.detail.replies.length === 0) {
            ListItem() {
              BgmSectionLoading({ message: '正在加载讨论楼层…', minHeight: 112 })
            }
          } else if (this.vm.errorMessage.length > 0 && this.vm.detail.replies.length === 0) {
            ListItem() {
              BgmErrorView({
                message: this.vm.errorMessage,
                onRetry: () => {
                  this.vm.load(
                    this.vm.detail.topicType,
                    this.vm.detail.topicId,
                    this.vm.detail.title,
                    this.vm.detail.groupName,
                    this.vm.detail.webUrl
                  );
                }
              })
            }
          } else if (this.vm.detail.replies.length === 0) {
            ListItem() {
              BgmEmptyView({
                title: '暂无回复或需登录查看',
                subtitle: '该讨论帖目前还没有公开楼层回复'
              })
            }
          } else {
            ForEach(this.vm.detail.replies, (reply: TopicReplyItem) => {
              ListItem() {
                this.buildReplyRow(reply)
              }
            }, (reply: TopicReplyItem) => `rep_${reply.postId}`)
          }
        }
        .width('100%')
        .height('100%')
        .clip(false)
        .cachedCount(3, true)
        .padding({ left: this.leftReaderPadding(), right: this.rightReaderPadding() })
        .contentStartOffset(8)
        .contentEndOffset(DesignTokens.pageContentEndOffset(this.session.bottomAvoidHeight))
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Center)
      .backgroundColor($r('app.color.bg_canvas'))
      .bindContentCover($$this.showImageViewer, this.buildImageViewerModal(), {
        modalTransition: ModalTransition.ALPHA
      })
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: true,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: this.vm.detail.groupName.length > 0 ? this.vm.detail.groupName : '超展开话题',
          subTitle: this.vm.detail.replies.length > 0 ? `${this.vm.detail.replies.length} 条楼层回复` : undefined
        }
      }
    })
    .bindToScrollable([this.scroller])
    .withTheme({ enableThemeColorMode: true })
    .backgroundColor($r('app.color.bg_canvas'))
    .onReady((ctx: NavDestinationContext) => {
      this.navPathStack = ctx.pathStack;
      const param: TopicDetailRouteParam | undefined = ctx.pathInfo.param as TopicDetailRouteParam | undefined;
      if (param !== undefined && param.topicId.length > 0) {
        this.vm.load(param.topicType, param.topicId, param.titleHint, param.sourceHint, param.webUrl);
      }
    })
  }
}
