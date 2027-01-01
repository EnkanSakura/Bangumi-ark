import { HdsNavDestination, HdsNavDestinationTitleMode } from '@kit.UIDesignKit';
import { RouteNames } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import {
  EpisodeDetailRouteParam,
  SubjectDetailRouteParam,
  TopicReplyItem
} from '../model/BangumiModels';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { openRichLink } from '../utils/RichLinkNavigator';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { EpisodeDetailViewModel } from '../viewmodel/EpisodeDetailViewModel';
import { BgmEmptyView, BgmErrorView, BgmSectionLoading } from '../views/components/CommonComponents';
import { BgmNetworkImage } from '../views/components/BgmNetworkImage';
import { BgmReactionsBar, BgmRichContentView } from '../views/components/BgmRichContentView';
import { ImageViewer, ImageViewerItem } from '../views/components/ImageViewer';

@Builder
export function EpisodeDetailPageBuilder() {
  EpisodeDetailPage()
}

@ComponentV2
struct EpisodeDetailPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();
  private vm: EpisodeDetailViewModel = new EpisodeDetailViewModel();

  @Local episodeId: number = 0;
  @Local subjectId: number = 0;
  @Local subjectTitle: string = '';
  @Local epNumberText: string = '';
  @Local epTitleHint: string = '';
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

  private openParentSubject(): void {
    if (this.subjectId <= 0) {
      return;
    }
    const param: SubjectDetailRouteParam = {
      subjectId: this.subjectId,
      titleHint: this.subjectTitle,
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
  private buildEpisodeHeaderCard() {
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        Text(`EP.${this.vm.episode.id > 0 ? this.vm.episode.displayNumber() : this.epNumberText}`)
          .fontSize(12)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .backgroundColor($r('app.color.ep_watched_bg'))
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .borderRadius(DesignTokens.RADIUS_XS)

        if (this.subjectTitle.length > 0) {
          Text(this.subjectTitle)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.session.accentStrongColor())
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
            .onClick(() => {
              this.openParentSubject();
            })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Text(this.vm.episode.displayTitle(this.session.settings.titleLanguage))
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .lineHeight(24)

      if (this.vm.episode.name.length > 0 && this.vm.episode.name !== this.vm.episode.nameCn) {
        Text(this.vm.episode.name)
          .fontSize(13)
          .fontColor($r('app.color.text_tertiary'))
      }

      Flex({ wrap: FlexWrap.Wrap }) {
        if (this.vm.episode.airDate.length > 0) {
          Text(`首播 ${this.vm.episode.airDate}`)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .margin({ right: 14, bottom: 2 })
        }
        if (this.vm.episode.duration.length > 0) {
          Text(`时长 ${this.vm.episode.duration}`)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .margin({ right: 14, bottom: 2 })
        }
        Text(`讨论 ${this.vm.replies.length > 0 ? this.vm.replies.length : this.vm.episode.commentCount}`)
          .fontSize(12)
          .fontColor(this.session.accentStrongColor())
          .margin({ bottom: 2 })
      }
      .width('100%')

      if (this.vm.episode.desc.length > 0) {
        Text(this.vm.episode.desc)
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .lineHeight(20)
          .width('100%')
          .padding(12)
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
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

      Column({ space: 5 }) {
        Row() {
          Text(reply.authorName.length > 0 ? reply.authorName : 'Bangumi 成员')
            .fontSize(this.session.settings.scaledFont(reply.isSubReply ? 12 : 13))
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)

          Text(`${reply.floorText}${reply.timeText.length > 0 ? ` · ${reply.timeText}` : ''}`)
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
            this.buildEpisodeHeaderCard()
          }

          ListItem() {
            Row() {
              Text('单集讨论吐槽')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Blank()
              Text(`共 ${this.vm.replies.length} 条`)
                .fontSize(12)
                .fontColor(this.session.accentStrongColor())
            }
            .width('100%')
            .padding({ top: 4, bottom: 2 })
          }

          if (this.vm.isLoading && this.vm.replies.length === 0) {
            ListItem() {
              BgmSectionLoading({ message: '正在加载单集讨论楼层…', minHeight: 112 })
            }
          } else if (this.vm.errorMessage.length > 0 && this.vm.replies.length === 0) {
            ListItem() {
              BgmErrorView({
                message: this.vm.errorMessage,
                onRetry: () => {
                  this.vm.load(this.episodeId, this.epTitleHint);
                }
              })
            }
          } else if (this.vm.replies.length === 0) {
            ListItem() {
              BgmEmptyView({
                title: '本话暂无公开讨论',
                subtitle: '稍后再来看看大家的吐槽吧'
              })
            }
          } else {
            ForEach(this.vm.replies, (reply: TopicReplyItem) => {
              ListItem() {
                this.buildReplyRow(reply)
              }
            }, (reply: TopicReplyItem) => `ep_rep_${reply.postId}`)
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
          mainTitle: `EP.${this.epNumberText.length > 0 ? this.epNumberText : this.vm.episode.displayNumber()} 单集讨论`,
          subTitle: this.subjectTitle.length > 0 ? this.subjectTitle : undefined
        }
      }
    })
    .bindToScrollable([this.scroller])
    .withTheme({ enableThemeColorMode: true })
    .backgroundColor($r('app.color.bg_canvas'))
    .onReady((ctx: NavDestinationContext) => {
      this.navPathStack = ctx.pathStack;
      const param: EpisodeDetailRouteParam | undefined = ctx.pathInfo.param as EpisodeDetailRouteParam | undefined;
      if (param !== undefined && param.episodeId > 0) {
        this.episodeId = param.episodeId;
        this.subjectId = param.subjectId;
        this.subjectTitle = param.subjectTitle;
        this.epNumberText = param.epNumberText;
        this.epTitleHint = param.epTitleHint;
        this.vm.load(param.episodeId, param.epTitleHint);
      }
    })
  }
}
