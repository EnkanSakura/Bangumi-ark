import { HdsNavDestination, HdsNavDestinationTitleMode, HideMode } from '@kit.UIDesignKit';
import { RouteNames } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import {
  BlogDetailData,
  BlogDetailRouteParam,
  SubjectDetailRouteParam,
  TopicReplyItem
} from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { openRichLink } from '../utils/RichLinkNavigator';
import { TimeFormatHelper } from '../utils/TimeFormatHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { BgmNetworkImage } from '../views/components/BgmNetworkImage';
import { BgmReactionsBar, BgmRichContentView } from '../views/components/BgmRichContentView';
import { ImageViewer, ImageViewerItem } from '../views/components/ImageViewer';
import {
  BgmErrorView,
  BgmSectionLoading
} from '../views/components/CommonComponents';

@Builder
export function BlogDetailPageBuilder() {
  BlogDetailPage()
}

@ComponentV2
struct BlogDetailPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();

  @Local blogId: string = '';
  @Local titleHint: string = '日志详情';
  @Local authorHint: string = '';
  @Local subjectIdHint: number = 0;
  @Local subjectTitleHint: string = '';
  @Local detail: BlogDetailData = new BlogDetailData();
  @Local isLoading: boolean = false;
  @Local errorMessage: string = '';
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

  private hasBodyContent(): boolean {
    return this.detail.content.length > 0 || (this.detail.contentHtml ?? '').length > 0;
  }

  private async loadData(id: string): Promise<void> {
    this.blogId = id;
    const cached: BlogDetailData | null = await BangumiRepository.loadCachedJsonAsync<BlogDetailData>(`blog_detail_${id}`);
    if (cached !== null && (cached.content.length > 0 || (cached.contentHtml ?? '').length > 0 || cached.title.length > 0)) {
      this.detail = cached;
    } else {
      this.isLoading = true;
    }
    this.errorMessage = '';
    const res: RepoResponse<BlogDetailData | null> = await BangumiRepository.fetchBlogDetail(id, this.session.webCookie);
    if (res.ok && res.data !== null) {
      this.detail = res.data;
    } else if (!this.hasBodyContent()) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
  }

  private openRelatedSubject(): void {
    const sid: number = this.detail.subjectId > 0 ? this.detail.subjectId : this.subjectIdHint;
    if (sid <= 0) {
      return;
    }
    const param: SubjectDetailRouteParam = {
      subjectId: sid,
      titleHint: this.detail.subjectTitle.length > 0 ? this.detail.subjectTitle : this.subjectTitleHint,
      coverHint: ''
    };
    this.navPathStack.pushPathByName(RouteNames.SUBJECT_DETAIL, param);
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
  private buildReplyRow(reply: TopicReplyItem) {
    Row({ space: 10 }) {
      if (reply.isSubReply) {
        Column().width(20)
      }
      BgmNetworkImage({
        imgUrl: reply.avatarUrl,
        imgWidth: reply.isSubReply ? 26 : 32,
        imgHeight: reply.isSubReply ? 26 : 32,
        imgRadius: reply.isSubReply ? 13 : 16,
        fallbackIcon: $r('sys.symbol.person_fill'),
        fallbackIconSize: 14
      })
      Column({ space: 4 }) {
        Row({ space: 6 }) {
          Text(reply.authorName.length > 0 ? reply.authorName : '班友')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.session.accentStrongColor())
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .constraintSize({ maxWidth: this.session.isContentWide() ? 220 : 140 })
          Text(reply.floorText)
            .fontSize(11)
            .fontColor($r('app.color.text_tertiary'))
            .maxLines(1)
            .flexShrink(0)
          Blank()
          if (reply.timeText.length > 0) {
            Text(TimeFormatHelper.formatDisplayTime(reply.timeText, this.session.settings.timeDisplayMode))
              .fontSize(10)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(1)
              .flexShrink(0)
          }
        }
        .width('100%')

        BgmRichContentView({
          contentHtml: reply.contentHtml ?? '',
          fallbackText: reply.content,
          baseFontSize: this.session.settings.scaledReaderFont(13),
          lineHeightRatio: 1.55,
          textColor: $r('app.color.text_primary'),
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
    .padding(reply.isSubReply ? 10 : 12)
    .backgroundColor(reply.isSubReply ? $r('app.color.bg_surface_muted') : $r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_SM)
    .alignItems(VerticalAlign.Top)
  }

  build() {
    HdsNavDestination() {
      Column() {
        List({ space: 10, scroller: this.scroller }) {
          ListItem() {
            Column()
              .width('100%')
              .height(Math.max(0, ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, false) + 4 - 10))
          }

          ListItem() {
            Column({ space: 12 }) {
              Text(this.detail.title.length > 0 ? this.detail.title : this.titleHint)
                .fontSize(19)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
                .lineHeight(26)

              Row({ space: 10 }) {
                BgmNetworkImage({
                  imgUrl: this.detail.authorAvatar,
                  imgWidth: 32,
                  imgHeight: 32,
                  imgRadius: 16,
                  fallbackIcon: $r('sys.symbol.person_fill'),
                  fallbackIconSize: 16
                })
                Column({ space: 2 }) {
                  Text(this.detail.authorName.length > 0 ? this.detail.authorName : this.authorHint)
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.session.accentStrongColor())
                  if (this.detail.createdAt.length > 0) {
                    Text(TimeFormatHelper.formatDisplayTime(this.detail.createdAt, this.session.settings.timeDisplayMode))
                      .fontSize(11)
                      .fontColor($r('app.color.text_tertiary'))
                  }
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
              }

              if (this.detail.subjectId > 0 || this.subjectIdHint > 0) {
                Button(`关联条目：${this.detail.subjectTitle.length > 0 ? this.detail.subjectTitle : this.subjectTitleHint}`, {
                  type: ButtonType.Capsule,
                  buttonStyle: ButtonStyleMode.NORMAL
                })
                  .height(32)
                  .fontSize(12)
                  .fontColor($r('app.color.bgm_blue'))
                  .backgroundColor($r('app.color.bgm_blue_soft'))
                  .padding({ left: 12, right: 12 })
                  .constraintSize({ maxWidth: '100%' })
                  .onClick(() => {
                    this.openRelatedSubject();
                  })
              }

              Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

              if (this.isLoading && !this.hasBodyContent()) {
                BgmSectionLoading({ message: '加载日志正文…', minHeight: 120 })
              } else if (this.errorMessage.length > 0 && !this.hasBodyContent()) {
                BgmErrorView({
                  message: this.errorMessage,
                  onRetry: () => {
                    this.loadData(this.blogId);
                  }
                })
              } else if (this.hasBodyContent()) {
                BgmRichContentView({
                  contentHtml: this.detail.contentHtml ?? '',
                  fallbackText: this.detail.content,
                  baseFontSize: this.session.settings.scaledReaderFont(15),
                  lineHeightRatio: 1.65,
                  textColor: $r('app.color.text_primary'),
                  onOpenLink: (url: string) => {
                    openRichLink(url, this.navPathStack, this.session);
                  },
                  onOpenImages: (items: ImageViewerItem[], idx: number) => {
                    this.openViewer(items, idx);
                  }
                })
              } else {
                Text('暂无正文内容')
                  .fontSize(this.session.settings.scaledReaderFont(15))
                  .fontColor($r('app.color.text_tertiary'))
                  .lineHeight(Math.round(this.session.settings.scaledReaderFont(15) * 1.65))
              }

              if ((this.detail.reactions ?? []).length > 0) {
                BgmReactionsBar({ reactions: this.detail.reactions ?? [] })
              }
            }
            .width('100%')
            .padding(16)
            .backgroundColor($r('app.color.bg_surface'))
            .borderRadius(DesignTokens.RADIUS_MD)
            .alignItems(HorizontalAlign.Start)
          }

          if (this.isLoading && this.detail.replies.length === 0) {
            ListItem() {
              BgmSectionLoading({ message: '加载回复楼层…', minHeight: 64 })
            }
          } else if (this.detail.replies.length > 0) {
            ListItem() {
              Text(`全部回复 (${this.detail.replies.length})`)
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_secondary'))
                .padding({ top: 4, bottom: 2 })
            }

            ForEach(this.detail.replies, (reply: TopicReplyItem) => {
              ListItem() {
                this.buildReplyRow(reply)
              }
            }, (reply: TopicReplyItem) => `brep_${reply.postId}`)
          }
        }
        .width('100%')
        .height('100%')
        .clip(false)
        .padding({ left: this.leftReaderPadding(), right: this.rightReaderPadding() })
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
      enableComponentSafeArea: false,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: '日志详情',
          subTitle: this.detail.authorName.length > 0 ? this.detail.authorName : this.authorHint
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
      const p: BlogDetailRouteParam | null | undefined = ctx.pathInfo.param as BlogDetailRouteParam | null | undefined;
      if (p !== null && p !== undefined && p.blogId.length > 0) {
        this.titleHint = p.titleHint;
        this.authorHint = p.authorHint;
        this.subjectIdHint = p.subjectIdHint;
        this.subjectTitleHint = p.subjectTitleHint;
        this.loadData(p.blogId);
      }
    })
  }
}
