import { FilterOption } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import { RakuenTopicItem } from '../model/BangumiModels';
import { ScrollHideDetector } from '../utils/ImmersiveHelper';
import { TimeFormatHelper } from '../utils/TimeFormatHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { RakuenChannelState, RakuenViewModel } from '../viewmodel/RakuenViewModel';
import { BgmEmptyView, BgmErrorView, BgmImmersiveRefresh, BgmLoadingView } from './components/CommonComponents';
import { BgmNetworkImage } from './components/BgmNetworkImage';

@ComponentV2
struct RakuenChannelPage {
  @Require @Param vm: RakuenViewModel;
  @Require @Param pageIndex: number;
  @Param scroller: Scroller = new Scroller();
  @Param topContentOffset: number = 100;
  @Event onOpenTopic: (topic: RakuenTopicItem) => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  private scrollDetector: ScrollHideDetector = new ScrollHideDetector();

  private currentState(): RakuenChannelState {
    return this.vm.stateAt(this.pageIndex);
  }

  private hasVisibleTopics(): boolean {
    const st: RakuenChannelState = this.currentState();
    if (st.errorMessage.length > 0 && st.allTopics.length === 0) {
      return false;
    }
    if ((st.isLoading || !st.initialized) && st.allTopics.length === 0) {
      return false;
    }
    return this.vm.visibleTopicsFor(st).length > 0;
  }

  private sourceNameMaxWidth(): number {
    if (this.session.isContentLarge()) {
      return 210;
    }
    if (this.session.isContentWide()) {
      return this.session.contentWidthVp >= 740 ? 160 : 140;
    }
    return 130;
  }

  @Builder
  private buildTopAndSearchHeader() {
    Column({ space: 0 }) {
      Column()
        .width('100%')
        .height(Math.max(0, this.topContentOffset + 4))

      Column() {
        Search({ value: this.vm.filterKeyword, placeholder: '筛选话题标题、小组或发帖人…' })
          .width('100%')
          .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
          .height(40)
          .caretStyle({ color: this.session.accentColor() })
          .cancelButton({ style: CancelButtonStyle.INPUT })
          .onChange((val: string) => {
            this.vm.updateKeyword(val);
          })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .padding({ top: 4, bottom: this.session.settings.listSpace() + 2 })
    }
    .width('100%')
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

          if (topic.sourceName.length > 0 && topic.authorName.length > 0) {
            Text(topic.sourceName)
              .fontSize(11)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .constraintSize({ maxWidth: this.sourceNameMaxWidth() })

            Text(`· ${topic.authorName}`)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          } else if (topic.sourceName.length > 0) {
            Text(topic.sourceName)
              .fontSize(11)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          } else if (topic.authorName.length > 0) {
            Text(topic.authorName)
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
      refreshing: this.currentState().isRefreshing,
      topOffset: this.topContentOffset,
      onRefresh: () => {
        this.vm.refresh(this.currentState().key);
      }
    }) {
      List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
        ListItemGroup({ header: this.buildTopAndSearchHeader(), space: this.session.settings.listSpace() }) {
          if (this.currentState().errorMessage.length > 0 && this.currentState().allTopics.length === 0) {
            ListItem() {
              Column() {
                Column() {
                  BgmErrorView({
                    message: this.currentState().errorMessage,
                    onRetry: () => {
                      this.vm.loadTopicsFor(this.currentState().key, false);
                    }
                  })
                }
                .width('100%')
                .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
          } else if ((this.currentState().isLoading || !this.currentState().initialized) && this.currentState().allTopics.length === 0) {
            ListItem() {
              Column() {
                Column() {
                  BgmLoadingView({ message: '正在同步超展开热帖…' })
                }
                .width('100%')
                .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
          } else if (this.vm.visibleTopicsFor(this.currentState()).length === 0) {
            ListItem() {
              Column() {
                Column() {
                  BgmEmptyView({
                    title: '没有匹配的超展开话题',
                    subtitle: this.vm.filterKeyword.length > 0 ? '尝试清空筛选词或切换其他讨论频道' : '请下拉刷新重新获取最新讨论'
                  })
                }
                .width('100%')
                .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
          } else {
            ForEach(this.vm.visibleTopicsFor(this.currentState()), (topic: RakuenTopicItem) => {
              ListItem() {
                this.buildTopicRow(topic)
              }
            }, (topic: RakuenTopicItem) => `${this.currentState().key}_${topic.topicType}_${topic.id}`)
          }
        }
      }
      .lanes(this.hasVisibleTopics() && this.session.isContentWide() ? 2 : 1, 12)
      .width('100%')
      .height('100%')
      .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_GRID })
      .padding({
        left: DesignTokens.pageMargin(this.session.contentBreakpoint),
        right: DesignTokens.pageMargin(this.session.contentBreakpoint)
      })
      .clip(false)
      .cachedCount(3, true)
      .contentEndOffset(DesignTokens.tabContentEndOffset(this.session.bottomAvoidHeight, this.session.hasBottomTabBar()))
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .onDidScroll((scrollOffset: number) => {
        if (this.vm.selectedChannelIndex !== this.pageIndex) {
          return;
        }
        const yOff: number = this.scroller.currentOffset()?.yOffset ?? 0;
        this.scrollDetector.onDidScroll(scrollOffset, yOff, (hidden: boolean) => {
          this.session.setBarsHidden(hidden);
        });
      })
    }
  }
}

@ComponentV2
export struct RakuenTabView {
  @Param vm: RakuenViewModel = new RakuenViewModel();
  @Param scrollers: Scroller[] = [];
  @Param topContentOffset: number = 100;
  @Event onOpenTopic: (topic: RakuenTopicItem) => void = () => {};

  private swiperController: SwiperController = new SwiperController();
  private readonly fallbackScroller: Scroller = new Scroller();
  private lastSwiperIndex: number = 0;

  aboutToAppear(): void {
    this.vm.ensureLoaded();
    this.lastSwiperIndex = this.vm.selectedChannelIndex;
  }

  @Monitor('vm.selectedChannelIndex')
  onChannelIndexChanged(): void {
    const targetIdx: number = this.vm.selectedChannelIndex;
    if (targetIdx === this.lastSwiperIndex) {
      return;
    }
    this.lastSwiperIndex = targetIdx;
    try {
      this.swiperController.changeIndex(targetIdx, true);
    } catch (e) {
      // Ignore if Swiper is not mounted yet
    }
  }

  private scrollerFor(idx: number): Scroller {
    if (idx >= 0 && idx < this.scrollers.length) {
      return this.scrollers[idx];
    }
    return this.fallbackScroller;
  }

  build() {
    Swiper(this.swiperController) {
      ForEach(this.vm.channelOptions, (opt: FilterOption, idx: number) => {
        RakuenChannelPage({
          vm: this.vm,
          pageIndex: idx,
          scroller: this.scrollerFor(idx),
          topContentOffset: this.topContentOffset,
          onOpenTopic: (t: RakuenTopicItem) => {
            this.onOpenTopic(t);
          }
        })
      }, (opt: FilterOption) => `rakuen_tab_${opt.key}`)
    }
    .index(this.vm.selectedChannelIndex)
    .loop(false)
    .indicator(false)
    .cachedCount(1)
    .duration(240)
    .curve(Curve.EaseOut)
    .clip(false)
    .width('100%')
    .height('100%')
    .onChange((index: number) => {
      this.lastSwiperIndex = index;
      this.vm.selectChannelByIndex(index);
    })
  }
}
