import { HdsNavDestination, HdsNavDestinationTitleMode, HideMode } from '@kit.UIDesignKit';
import { RouteNames } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import {
  GroupDetailData,
  GroupDetailRouteParam,
  GroupTopicSummary,
  TopicDetailRouteParam
} from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { BgmNetworkImage } from '../views/components/BgmNetworkImage';
import {
  BgmEmptyView,
  BgmErrorView,
  BgmLoadingView
} from '../views/components/CommonComponents';

@Builder
export function GroupDetailPageBuilder() {
  GroupDetailPage()
}

@ComponentV2
struct GroupDetailPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();

  @Local groupSlug: string = '';
  @Local nameHint: string = '小组详情';
  @Local iconHint: string = '';
  @Local memberHint: string = '';
  @Local detail: GroupDetailData = new GroupDetailData();
  @Local isLoading: boolean = false;
  @Local errorMessage: string = '';

  private async loadData(slug: string): Promise<void> {
    this.groupSlug = slug;
    const cached: GroupDetailData | null = BangumiRepository.loadCachedJson<GroupDetailData>(`group_detail_${slug}`);
    if (cached !== null && (cached.name.length > 0 || cached.topics.length > 0)) {
      this.detail = cached;
    } else {
      this.isLoading = true;
    }
    this.errorMessage = '';
    const res: RepoResponse<GroupDetailData | null> = await BangumiRepository.fetchGroupDetail(slug);
    if (res.ok && res.data !== null) {
      this.detail = res.data;
    } else if (this.detail.topics.length === 0) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
  }

  private openTopic(t: GroupTopicSummary): void {
    const param: TopicDetailRouteParam = {
      topicId: t.topicId,
      topicType: 'group',
      titleHint: t.title,
      sourceHint: this.detail.name.length > 0 ? this.detail.name : this.nameHint,
      webUrl: t.webUrl
    };
    this.navPathStack.pushPathByName(RouteNames.TOPIC_DETAIL, param);
  }

  build() {
    HdsNavDestination() {
      Column() {
        if (this.isLoading && this.detail.topics.length === 0) {
          Scroll(this.scroller) {
            BgmLoadingView({ message: '加载小组介绍与热门话题…' })
          }
          .padding({ top: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, false) + 8 })
          .width('100%')
          .height('100%')
        } else if (this.errorMessage.length > 0 && this.detail.topics.length === 0) {
          Scroll(this.scroller) {
            BgmErrorView({
              message: this.errorMessage,
              onRetry: () => {
                this.loadData(this.groupSlug);
              }
            })
          }
          .padding({ top: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, false) + 8 })
          .width('100%')
          .height('100%')
        } else {
          List({ space: 10, scroller: this.scroller }) {
            ListItem() {
              Column({ space: 10 }) {
                Row({ space: 12 }) {
                  BgmNetworkImage({
                    imgUrl: this.detail.iconUrl.length > 0 ? this.detail.iconUrl : this.iconHint,
                    imgWidth: 52,
                    imgHeight: 52,
                    imgRadius: 12,
                    fallbackIcon: $r('sys.symbol.person_2'),
                    fallbackIconSize: 22
                  })
                  Column({ space: 4 }) {
                    Text(this.detail.name.length > 0 ? this.detail.name : this.nameHint)
                      .fontSize(17)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                    Text(this.detail.memberText.length > 0 ? this.detail.memberText : this.memberHint)
                      .fontSize(12)
                      .fontColor(this.session.accentStrongColor())
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                }
                if (this.detail.description.length > 0) {
                  Text(this.detail.description)
                    .fontSize(13)
                    .fontColor($r('app.color.text_secondary'))
                    .lineHeight(20)
                }
              }
              .width('100%')
              .padding(14)
              .backgroundColor($r('app.color.bg_surface'))
              .borderRadius(DesignTokens.RADIUS_MD)
              .alignItems(HorizontalAlign.Start)
            }

            ListItem() {
              Text(`小组话题 (${this.detail.topics.length})`)
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_secondary'))
                .padding({ top: 4, bottom: 2 })
            }

            if (this.detail.topics.length === 0) {
              ListItem() {
                BgmEmptyView({ title: '暂无公开话题', subtitle: '下拉刷新重试' })
              }
            } else {
              ForEach(this.detail.topics, (t: GroupTopicSummary) => {
                ListItem() {
                  Row({ space: 10 }) {
                    Column({ space: 5 }) {
                      Text(t.title)
                        .fontSize(this.session.settings.scaledFont(14))
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.text_primary'))
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      Row({ space: 8 }) {
                        if (t.authorName.length > 0) {
                          Text(t.authorName)
                            .fontSize(11)
                            .fontColor($r('app.color.text_secondary'))
                        }
                        if (t.lastPostTime.length > 0) {
                          Text(t.lastPostTime)
                            .fontSize(11)
                            .fontColor($r('app.color.text_tertiary'))
                        }
                      }
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    Text(`+${t.replyCount}`)
                      .fontSize(11)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.session.accentStrongColor())
                      .backgroundColor(this.session.accentSoftColor())
                      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                      .borderRadius(DesignTokens.RADIUS_PILL)
                  }
                  .width('100%')
                  .padding(this.session.settings.cardPadding())
                  .backgroundColor($r('app.color.bg_surface'))
                  .borderRadius(DesignTokens.RADIUS_MD)
                  .onClick(() => {
                    this.openTopic(t);
                  })
                }
              }, (t: GroupTopicSummary) => `grpt_${t.topicId}`)
            }
          }
          .width('100%')
          .height('100%')
          .constraintSize({ maxWidth: 920 })
          .padding({ left: DesignTokens.SPACE_LG, right: DesignTokens.SPACE_LG })
          .contentStartOffset(ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, false) + 6)
          .contentEndOffset(this.session.bottomAvoidHeight + 28)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
        }
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Center)
      .backgroundColor($r('app.color.bg_canvas'))
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: false,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: this.detail.name.length > 0 ? this.detail.name : this.nameHint,
          subTitle: this.detail.memberText.length > 0 ? this.detail.memberText : 'Bangumi 小组'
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
      const p: GroupDetailRouteParam | null | undefined = ctx.pathInfo.param as GroupDetailRouteParam | null | undefined;
      if (p !== null && p !== undefined && p.groupSlug.length > 0) {
        this.nameHint = p.nameHint;
        this.iconHint = p.iconHint;
        this.memberHint = p.memberHint;
        this.loadData(p.groupSlug);
      }
    })
  }
}
