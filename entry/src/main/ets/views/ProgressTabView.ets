import { LengthMetrics } from '@kit.ArkUI';
import { FilterOption } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import { EpisodeItem, SubjectItem } from '../model/BangumiModels';
import { ImmersiveHelper, ScrollHideDetector } from '../utils/ImmersiveHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { ProgressFilterState, ProgressSubjectCardVM, ProgressViewModel } from '../viewmodel/ProgressViewModel';
import {
  BgmEmptyView,
  BgmEpisodeActionSheetContent,
  BgmEpisodeGridCell,
  BgmErrorView,
  BgmImmersiveRefresh,
  BgmLoadingView
} from './components/CommonComponents';
import { BgmNetworkImage } from './components/BgmNetworkImage';

@ComponentV2
struct ProgressFilterPage {
  @Require @Param vm: ProgressViewModel;
  @Require @Param pageIndex: number;
  @Require @Param isLocalMode: boolean;
  @Param scroller: Scroller = new Scroller();
  @Param topContentOffset: number = 80;
  @Event onOpenSubject: (subject: SubjectItem, cardId: string) => void = () => {};
  @Event onOpenEpisodeMenu: (card: ProgressSubjectCardVM, ep: EpisodeItem) => void = () => {};
  @Event onShowToast: (message: string) => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  private scrollDetector: ScrollHideDetector = new ScrollHideDetector();

  private currentState(): ProgressFilterState {
    return this.isLocalMode ? this.vm.localState : this.vm.stateAt(this.pageIndex);
  }

  private handleTapEpisode(card: ProgressSubjectCardVM, ep: EpisodeItem): void {
    const action: string = this.session.settings.episodeTapAction;
    if (action === 'sheet' || action === 'preview') {
      this.onOpenEpisodeMenu(card, ep);
      return;
    }
    this.vm.toggleEpisode(card, ep).then((msg: string) => {
      this.onShowToast(msg);
    });
  }

  private openCardDetail(card: ProgressSubjectCardVM): void {
    const stub: SubjectItem = new SubjectItem();
    stub.id = card.subjectId;
    stub.subjectType = card.subjectType;
    stub.name = card.subTitle;
    stub.nameCn = card.title;
    stub.coverUrl = card.coverUrl;
    this.onOpenSubject(stub, `prog_card_${card.subjectId}`);
  }

  private visibleEpisodes(card: ProgressSubjectCardVM): EpisodeItem[] {
    const showUnaired: boolean = this.session.settings.showUnairedEpisodes;
    const filtered: EpisodeItem[] = [];
    for (let i: number = 0; i < card.episodes.length && filtered.length < 24; i++) {
      const ep: EpisodeItem = card.episodes[i];
      if (!showUnaired && !ep.isAired() && ep.userStatus === 0) {
        continue;
      }
      filtered.push(ep);
    }
    return filtered;
  }

  private hasCards(): boolean {
    return this.currentState().cards.length > 0;
  }

  @Builder
  private buildLegendBar() {
    Flex({
      wrap: FlexWrap.Wrap,
      alignItems: ItemAlign.Center,
      space: { main: LengthMetrics.vp(12), cross: LengthMetrics.vp(6) }
    }) {
      Row({ space: 4 }) {
        Column()
          .width(10)
          .height(10)
          .borderRadius(2)
          .backgroundColor($r('app.color.ep_watched_bg'))
        Text('看过')
          .fontSize(11)
          .fontColor($r('app.color.text_tertiary'))
      }
      Row({ space: 4 }) {
        Column()
          .width(10)
          .height(10)
          .borderRadius(2)
          .backgroundColor($r('app.color.ep_air_bg'))
          .border({ width: 0.6, color: $r('app.color.bgm_blue') })
        Text('已播未看')
          .fontSize(11)
          .fontColor($r('app.color.text_tertiary'))
      }
      Row({ space: 4 }) {
        Column()
          .width(10)
          .height(10)
          .borderRadius(2)
          .backgroundColor($r('app.color.ep_queue_bg'))
        Text('想看')
          .fontSize(11)
          .fontColor($r('app.color.text_tertiary'))
      }
      Row({ space: 4 }) {
        Column()
          .width(10)
          .height(10)
          .borderRadius(2)
          .backgroundColor($r('app.color.ep_drop_bg'))
        Text('抛弃')
          .fontSize(11)
          .fontColor($r('app.color.text_tertiary'))
      }
      Text('长按格子可批量')
        .fontSize(11)
        .fontColor(this.session.accentStrongColor())
    }
    .width('100%')
    .padding({ top: 4, bottom: 2 })
  }

  @Builder
  private buildTopHeader() {
    Column() {
      Column()
        .width('100%')
        .height(this.topContentOffset + 6)
      if (this.hasCards()) {
        this.buildLegendBar()
      }
    }
    .width('100%')
    .padding({ bottom: this.hasCards() ? this.session.settings.listSpace() : 0 })
  }

  @Builder
  private buildProgressCard(card: ProgressSubjectCardVM) {
    Column({ space: 12 }) {
      Row({ space: 12 }) {
        Column() {
          BgmNetworkImage({
            imgUrl: card.coverUrl,
            imgWidth: 64,
            imgHeight: 90,
            imgRadius: DesignTokens.RADIUS_SM,
            fallbackIcon: $r('sys.symbol.picture'),
            fallbackIconSize: 20
          })
        }
        .onClick(() => {
          this.openCardDetail(card);
        })

        Column({ space: 6 }) {
          Row({ space: 8 }) {
            Text(this.session.settings.formatTitle(card.title, card.subTitle))
              .fontSize(this.session.settings.scaledFont(15))
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
              .onClick(() => {
                this.openCardDetail(card);
              })

            Button('+1', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .height(28)
              .padding({ left: 12, right: 12 })
              .enabled(!card.isSyncing)
              .onClick(() => {
                ImmersiveHelper.triggerLightHaptic(this.session.settings.enableGridHaptic);
                this.vm.watchNextEpisode(card).then((msg: string) => {
                  this.onShowToast(msg);
                });
              })
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)

          Row() {
            Text(card.progressLabel)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.bgm_blue'))
            Blank()
            if (!card.isCloud) {
              Button('移除', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.TEXTUAL })
                .height(24)
                .fontSize(11)
                .fontColor($r('app.color.text_tertiary'))
                .padding({ left: 6, right: 6 })
                .onClick(() => {
                  this.vm.removeLocalCard(card.subjectId);
                })
            }
          }
          .width('100%')

          Progress({ value: Math.round(card.progressRatio * 100), total: 100, type: ProgressType.Linear })
            .width('100%')
            .color($r('app.color.ep_watched_bg'))
            .backgroundColor($r('app.color.bg_surface_muted'))
            .style({ strokeWidth: 6, enableSmoothEffect: true })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        .justifyContent(FlexAlign.SpaceBetween)
        .constraintSize({ minHeight: 90 })
      }
      .width('100%')

      if (card.episodes.length > 0) {
        Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
          ForEach(this.visibleEpisodes(card), (ep: EpisodeItem) => {
            Column() {
              BgmEpisodeGridCell({
                episode: ep,
                onTapEpisode: (target: EpisodeItem) => {
                  this.handleTapEpisode(card, target);
                },
                onLongPressEpisode: (target: EpisodeItem) => {
                  this.onOpenEpisodeMenu(card, target);
                }
              })
            }
            .margin({ right: 6, bottom: 6 })
          }, (ep: EpisodeItem) => `p_${card.subjectId}_${ep.id}_${ep.userStatus}`)

          if (card.episodes.length > 24) {
            Button(`+${card.episodes.length - 24} 全部`, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
              .height(30)
              .fontSize(11)
              .fontColor(this.session.accentStrongColor())
              .backgroundColor(this.session.accentSoftColor())
              .padding({ left: 10, right: 10 })
              .margin({ bottom: 6 })
              .onClick(() => {
                this.openCardDetail(card);
              })
          }
        }
        .width('100%')
      } else {
        Text('点击封面进入详情查看全部章节')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
      }
    }
    .width('100%')
    .padding(this.session.settings.cardPadding())
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
    .id(`prog_card_${card.subjectId}`)
  }

  build() {
    BgmImmersiveRefresh({
      refreshing: this.currentState().isRefreshing,
      topOffset: this.topContentOffset,
      onRefresh: () => {
        this.vm.refresh(this.isLocalMode ? undefined : this.pageIndex);
      }
    }) {
      List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
        ListItemGroup({ header: this.buildTopHeader(), space: this.session.settings.listSpace() }) {
          if ((this.currentState().isLoading || !this.currentState().initialized) && this.currentState().cards.length === 0) {
            ListItem() {
              Column() {
                Column() {
                  BgmLoadingView({ message: '正在同步追番进度格子…' })
                }
                .width('100%')
                .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
          } else if (this.currentState().errorMessage.length > 0 && this.currentState().cards.length === 0) {
            ListItem() {
              Column() {
                Column() {
                  BgmErrorView({
                    message: this.currentState().errorMessage,
                    onRetry: () => {
                      this.vm.refresh(this.isLocalMode ? undefined : this.pageIndex);
                    }
                  })
                }
                .width('100%')
                .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
          } else if (this.currentState().cards.length === 0) {
            ListItem() {
              Column() {
                Column() {
                  BgmEmptyView({
                    title: this.isLocalMode ? '还没有正在追的番剧' : '当前分类还没有追番条目',
                    subtitle: this.isLocalMode
                      ? '你可以一键导入今日热播新番体验五态进度格子，或在条目详情页加入追番（如需同步云端进度，可前往「时光机 → 应用设置」绑定账号）'
                      : '去「发现」逛逛每日放送或高分榜，将喜欢的作品标记为在看吧',
                    actionLabel: this.isLocalMode ? '导入今日热播新番体验' : '',
                    onAction: () => {
                      this.vm.importTodayPopularAnime().then((msg: string) => {
                        this.onShowToast(msg);
                      });
                    }
                  })
                }
                .width('100%')
                .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
          } else {
            ForEach(this.currentState().cards, (card: ProgressSubjectCardVM) => {
              ListItem() {
                this.buildProgressCard(card)
              }
            }, (card: ProgressSubjectCardVM) => `prog_${this.currentState().filterType}_${card.subjectId}_${card.watchedCount}_${card.episodes.length}_${this.session.settings.showUnairedEpisodes}`)
          }
        }
      }
      .lanes(this.hasCards() && this.session.isContentWide() ? 2 : 1, 12)
      .width('100%')
      .height('100%')
      .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_GRID })
      .clip(false)
      .cachedCount(3, true)
      .padding({
        left: DesignTokens.pageMargin(this.session.contentBreakpoint),
        right: DesignTokens.pageMargin(this.session.contentBreakpoint)
      })
      .contentEndOffset(DesignTokens.tabContentEndOffset(this.session.bottomAvoidHeight, this.session.hasBottomTabBar()))
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .onDidScroll((scrollOffset: number) => {
        if (!this.isLocalMode && this.vm.selectedFilterIndex !== this.pageIndex) {
          return;
        }
        const curY: number = this.scroller.currentOffset()?.yOffset ?? 0;
        this.scrollDetector.onDidScroll(scrollOffset, curY, (hidden: boolean) => {
          this.session.setBarsHidden(hidden);
        });
      })
    }
  }
}

@ComponentV2
export struct ProgressTabView {
  @Param vm: ProgressViewModel = new ProgressViewModel();
  @Param scrollers: Scroller[] = [];
  @Param topContentOffset: number = 80;
  @Event onOpenSubject: (subject: SubjectItem, cardId: string) => void = () => {};
  @Event onOpenEpisodeDiscussion: (card: ProgressSubjectCardVM, ep: EpisodeItem) => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  @Local showEpisodeSheet: boolean = false;
  @Local activeCard: ProgressSubjectCardVM | null = null;
  @Local activeEpisode: EpisodeItem = new EpisodeItem();

  private swiperController: SwiperController = new SwiperController();
  private readonly fallbackScroller: Scroller = new Scroller();
  private lastSwiperIndex: number = 0;

  aboutToAppear(): void {
    this.vm.ensureLoaded();
    this.lastSwiperIndex = this.vm.selectedFilterIndex;
  }

  @Monitor('vm.selectedFilterIndex')
  onFilterIndexChanged(): void {
    if (!this.session.isLoggedIn) {
      return;
    }
    const targetIdx: number = this.vm.selectedFilterIndex;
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

  private showToast(message: string): void {
    if (message.length === 0) {
      return;
    }
    try {
      this.getUIContext().getPromptAction().showToast({ message: message, duration: 1800 });
    } catch (e) {
      // Ignore toast failure if context is detaching
    }
  }

  private openEpisodeMenu(card: ProgressSubjectCardVM, ep: EpisodeItem): void {
    this.activeCard = card;
    this.activeEpisode = ep;
    this.showEpisodeSheet = true;
  }

  @Builder
  private buildEpisodeSheet() {
    BgmEpisodeActionSheetContent({
      episode: this.activeEpisode,
      subjectTitle: this.activeCard !== null ? this.activeCard.title : '',
      showDiscussionAction: true,
      onSelectStatus: (statusCode: number) => {
        const cardRef: ProgressSubjectCardVM | null = this.activeCard;
        const epRef: EpisodeItem = this.activeEpisode;
        this.showEpisodeSheet = false;
        if (cardRef !== null) {
          this.vm.setEpisodeStatus(cardRef, epRef, statusCode).then((msg: string) => {
            this.showToast(msg);
          });
        }
      },
      onWatchUpTo: () => {
        const cardRef: ProgressSubjectCardVM | null = this.activeCard;
        const epRef: EpisodeItem = this.activeEpisode;
        this.showEpisodeSheet = false;
        if (cardRef !== null) {
          this.vm.watchUpToEpisode(cardRef, epRef).then((msg: string) => {
            this.showToast(msg);
          });
        }
      },
      onOpenDiscussion: () => {
        const cardRef: ProgressSubjectCardVM | null = this.activeCard;
        const epRef: EpisodeItem = this.activeEpisode;
        this.showEpisodeSheet = false;
        if (cardRef !== null) {
          this.onOpenEpisodeDiscussion(cardRef, epRef);
        }
      },
      onClose: () => {
        this.showEpisodeSheet = false;
      }
    })
  }

  build() {
    Column() {
      if (this.session.isLoggedIn && this.session.currentUser.username.length > 0) {
        Swiper(this.swiperController) {
          ForEach(this.vm.filterOptions, (opt: FilterOption, idx: number) => {
            ProgressFilterPage({
              vm: this.vm,
              pageIndex: idx,
              isLocalMode: false,
              scroller: this.scrollerFor(idx),
              topContentOffset: this.topContentOffset,
              onOpenSubject: (s: SubjectItem, cardId: string) => {
                this.onOpenSubject(s, cardId);
              },
              onOpenEpisodeMenu: (card: ProgressSubjectCardVM, ep: EpisodeItem) => {
                this.openEpisodeMenu(card, ep);
              },
              onShowToast: (msg: string) => {
                this.showToast(msg);
              }
            })
          }, (opt: FilterOption) => `prog_tab_${opt.key}`)
        }
        .index(this.vm.selectedFilterIndex)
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
          this.vm.selectFilterByIndex(index);
        })
      } else {
        ProgressFilterPage({
          vm: this.vm,
          pageIndex: 0,
          isLocalMode: true,
          scroller: this.scrollerFor(0),
          topContentOffset: this.topContentOffset,
          onOpenSubject: (s: SubjectItem, cardId: string) => {
            this.onOpenSubject(s, cardId);
          },
          onOpenEpisodeMenu: (card: ProgressSubjectCardVM, ep: EpisodeItem) => {
            this.openEpisodeMenu(card, ep);
          },
          onShowToast: (msg: string) => {
            this.showToast(msg);
          }
        })
      }
    }
    .clip(false)
    .width('100%')
    .height('100%')
    .bindSheet($$this.showEpisodeSheet, this.buildEpisodeSheet(), {
      detents: [SheetSize.FIT_CONTENT, SheetSize.MEDIUM],
      preferType: this.session.sheetPreferType(false),
      radius: ImmersiveHelper.buildSheetRadius(),
      dragBar: true,
      showClose: false,
      systemMaterial: ImmersiveHelper.buildSheetMaterial(this.session.settings.materialStyle),
      onDisappear: () => {
        this.showEpisodeSheet = false;
      }
    })
  }
}
