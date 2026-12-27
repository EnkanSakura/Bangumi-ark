import { HdsNavDestination, HdsNavDestinationTitleMode } from '@kit.UIDesignKit';
import { DesignTokens } from '../common/DesignTokens';
import { TopicDetailRouteParam, TopicReplyItem } from '../model/BangumiModels';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { TopicDetailViewModel } from '../viewmodel/TopicDetailViewModel';
import { BgmEmptyView, BgmErrorView, BgmLoadingView } from '../views/components/CommonComponents';
import { BgmNetworkImage } from '../views/components/BgmNetworkImage';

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
          Text(this.vm.detail.createdAt.length > 0 ? `#1 · ${this.vm.detail.createdAt}` : '#1 楼主')
            .fontSize(11)
            .fontColor($r('app.color.text_tertiary'))
        }
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')

      if (this.vm.detail.content.length > 0) {
        Text(this.vm.detail.content)
          .fontSize(this.session.settings.scaledFont(14))
          .fontColor($r('app.color.text_primary'))
          .lineHeight(22)
      } else {
        Text(`（该话题主楼无正文或需在 ${this.session.settings.siteDomain} 网页端登录后查看完整内容）`)
          .fontSize(13)
          .fontColor($r('app.color.text_tertiary'))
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

          Text(`${reply.floorText}${reply.timeText.length > 0 ? ` · ${reply.timeText}` : ''}`)
            .fontSize(11)
            .fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')

        Text(reply.content)
          .fontSize(this.session.settings.scaledFont(reply.isSubReply ? 13 : 14))
          .fontColor($r('app.color.text_secondary'))
          .lineHeight(21)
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
        if (this.vm.isLoading && this.vm.detail.content.length === 0 && this.vm.detail.replies.length === 0) {
          Scroll(this.scroller) {
            BgmLoadingView({ message: '正在加载话题正文与楼层…' })
          }
          .clip(false)
          .width('100%')
          .height('100%')
        } else if (this.vm.errorMessage.length > 0 && this.vm.detail.replies.length === 0) {
          Scroll(this.scroller) {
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
          .clip(false)
          .width('100%')
          .height('100%')
        } else {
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

            if (this.vm.detail.replies.length === 0) {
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
          .constraintSize({ maxWidth: 860 })
          .padding({ left: DesignTokens.SPACE_LG, right: DesignTokens.SPACE_LG })
          .contentStartOffset(8)
          .contentEndOffset(this.session.bottomAvoidHeight + 24)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_canvas'))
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
