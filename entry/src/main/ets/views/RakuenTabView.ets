import { DesignTokens } from '../common/DesignTokens';
import { RakuenTopicItem } from '../model/BangumiModels';
import { ScrollHideDetector } from '../utils/ImmersiveHelper';
import { TimeFormatHelper } from '../utils/TimeFormatHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { RakuenViewModel } from '../viewmodel/RakuenViewModel';
import { BgmEmptyView, BgmErrorView, BgmImmersiveRefresh, BgmLoadingView } from './components/CommonComponents';
import { BgmNetworkImage } from './components/BgmNetworkImage';

@ComponentV2
export struct RakuenTabView {
  @Param vm: RakuenViewModel = new RakuenViewModel();
  @Param scroller: Scroller = new Scroller();
  @Param topContentOffset: number = 100;
  @Event onOpenTopic: (topic: RakuenTopicItem) => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  private scrollDetector: ScrollHideDetector = new ScrollHideDetector();

  aboutToAppear(): void {
    this.vm.ensureLoaded();
  }

  private topicTypeTag(topicType: string): string {
    if (topicType === 'group') {
      return '小组';
    }
    if (topicType === 'subject') {
      return '条目';
    }
    if (topicType === 'ep') {
      return '章节';
    }
    if (topicType === 'crt' || topicType === 'prsn') {
      return '人物';
    }
    return '讨论';
  }

  @Builder
  private buildTopicRow(topic: RakuenTopicItem) {
    Row({ space: 12 }) {
      BgmNetworkImage({
        imgUrl: topic.avatarUrl,
        imgWidth: 38,
        imgHeight: 38,
        imgRadius: DesignTokens.RADIUS_SM,
        fallbackIcon: $r('sys.symbol.person_fill'),
        fallbackIconSize: 18
      })

      Column({ space: 6 }) {
        Row({ space: 8 }) {
          Text(topic.title)
            .fontSize(this.session.settings.scaledFont(14))
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .lineHeight(20)
            .layoutWeight(1)

          Text(`+${topic.replyCount}`)
            .fontSize(11)
            .fontWeight(FontWeight.Bold)
            .fontColor(topic.replyCount >= 20 ? this.session.accentStrongColor() : $r('app.color.text_secondary'))
            .backgroundColor(topic.replyCount >= 20 ? this.session.accentSoftColor() : $r('app.color.bg_surface_muted'))
            .padding({ left: 7, right: 7, top: 3, bottom: 3 })
            .borderRadius(DesignTokens.RADIUS_PILL)
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)

        Row({ space: 6 }) {
          Text(this.topicTypeTag(topic.topicType))
            .fontSize(10)
            .fontColor($r('app.color.bgm_blue'))
            .backgroundColor($r('app.color.bgm_blue_soft'))
            .padding({ left: 5, right: 5, top: 1, bottom: 1 })
            .borderRadius(4)

          if (topic.sourceName.length > 0) {
            Text(topic.sourceName)
              .fontSize(11)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .constraintSize({ maxWidth: 130 })
          }

          if (topic.authorName.length > 0) {
            Text(`· ${topic.authorName}`)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          } else {
            Blank()
          }

          if (topic.timeText.length > 0) {
            Text(TimeFormatHelper.formatDisplayTime(topic.timeText, this.session.settings.timeDisplayMode))
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(1)
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding(this.session.settings.cardPadding())
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
    .onClick(() => {
      this.onOpenTopic(topic);
    })
  }

  build() {
    BgmImmersiveRefresh({
      refreshing: this.vm.isRefreshing,
      topOffset: this.topContentOffset,
      onRefresh: () => {
        this.vm.refresh();
      }
    }) {
      List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
        ListItem() {
          Column()
            .width('100%')
            .height(Math.max(0, this.topContentOffset + 4 - this.session.settings.listSpace()))
        }

        ListItem() {
          Search({ value: this.vm.filterKeyword, placeholder: '筛选话题标题、小组或发帖人…' })
            .width('100%')
            .height(40)
            .caretStyle({ color: this.session.accentColor() })
            .cancelButton({ style: CancelButtonStyle.INPUT })
            .onChange((val: string) => {
              this.vm.updateKeyword(val);
            })
        }
        .padding({ left: DesignTokens.pageMargin(this.session.breakpoint), right: DesignTokens.pageMargin(this.session.breakpoint), top: 4, bottom: 2 })

        if (this.vm.isLoading && this.vm.allTopics.length === 0) {
          ListItem() {
            BgmLoadingView({ message: '正在同步超展开热帖…' })
          }
        } else if (this.vm.errorMessage.length > 0 && this.vm.allTopics.length === 0) {
          ListItem() {
            BgmErrorView({
              message: this.vm.errorMessage,
              onRetry: () => {
                this.vm.loadTopics(false);
              }
            })
          }
        } else if (this.vm.visibleTopics.length === 0) {
          ListItem() {
            BgmEmptyView({
              title: '没有匹配的超展开话题',
              subtitle: this.vm.filterKeyword.length > 0 ? '尝试清空筛选词或切换其他讨论频道' : '请下拉刷新重新获取最新讨论'
            })
          }
        } else {
          ForEach(this.vm.visibleTopics, (topic: RakuenTopicItem) => {
            ListItem() {
              this.buildTopicRow(topic)
            }
            .padding({ left: DesignTokens.pageMargin(this.session.breakpoint), right: DesignTokens.pageMargin(this.session.breakpoint) })
          }, (topic: RakuenTopicItem) => `${topic.topicType}_${topic.id}`)
        }
      }
      .width('100%')
      .height('100%')
      .constraintSize({ maxWidth: 920 })
      .clip(false)
      .cachedCount(3, true)
      .contentEndOffset(DesignTokens.tabContentEndOffset(this.session.bottomAvoidHeight))
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .onDidScroll((scrollOffset: number) => {
        const yOff: number = this.scroller.currentOffset()?.yOffset ?? 0;
        this.scrollDetector.onDidScroll(scrollOffset, yOff, (hidden: boolean) => {
          this.session.setBarsHidden(hidden);
        });
      })
    }
  }
}
