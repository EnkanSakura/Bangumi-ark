import { LengthMetrics, SubHeaderV2, SubHeaderV2Title } from '@kit.ArkUI';
import { CollectionTypeCode, FilterOption, SubjectTypeCode } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import { LocalTrackedRecord, SubjectItem, UserCollectionItem } from '../model/BangumiModels';
import { ImmersiveHelper, ScrollHideDetector } from '../utils/ImmersiveHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { TimelineFeedState, TimelineViewModel } from '../viewmodel/TimelineViewModel';
import {
  BgmAppIcon,
  BgmEmptyView,
  BgmErrorView,
  BgmImmersiveRefresh,
  BgmLoadingView,
  BgmNativeSegmentControl,
  BgmScoreBadge
} from './components/CommonComponents';
import { BgmNetworkImage } from './components/BgmNetworkImage';

@ComponentV2
struct TimelineStatusPage {
  @Require @Param vm: TimelineViewModel;
  @Require @Param statusIndex: number;
  @Param scroller: Scroller = new Scroller();
  @Event onOpenSubject: (subject: SubjectItem, cardId: string) => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  private scrollDetector: ScrollHideDetector = new ScrollHideDetector();

  private currentState(): TimelineFeedState {
    return this.vm.stateAt(this.vm.mineSubjectTypeIndex, this.statusIndex);
  }

  private openSubjectById(subjectId: number, title: string, cover: string, cardId: string): void {
    if (subjectId <= 0) {
      return;
    }
    const stub: SubjectItem = new SubjectItem();
    stub.id = subjectId;
    stub.nameCn = title;
    stub.coverUrl = cover;
    this.onOpenSubject(stub, cardId);
  }

  private hasItems(): boolean {
    const st: TimelineFeedState = this.currentState();
    if (st.errorMessage.length > 0 && st.items.length === 0) {
      return false;
    }
    if ((st.isLoading || !st.initialized) && st.items.length === 0) {
      return false;
    }
    return st.items.length > 0;
  }

  @Builder
  private buildTopSpacer() {
    Column()
      .width('100%')
      .height(4)
  }

  @Builder
  private buildCollectionRow(col: UserCollectionItem) {
    Row({ space: 12 }) {
      BgmNetworkImage({
        imgUrl: col.coverUrl,
        imgWidth: 62,
        imgHeight: 86,
        imgRadius: DesignTokens.RADIUS_SM,
        fallbackIcon: $r('sys.symbol.picture'),
        fallbackIconSize: 20
      })

      Column({ space: 5 }) {
        Text(col.displayTitle(this.session.settings.titleLanguage))
          .fontSize(this.session.settings.scaledFont(15))
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Flex({
          wrap: FlexWrap.Wrap,
          alignItems: ItemAlign.Center,
          space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(4) }
        }) {
          Text(SubjectTypeCode.actionVerb(col.subjectType, col.collectionType))
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.session.accentStrongColor())
            .backgroundColor(this.session.accentSoftColor())
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(4)

          if (col.rate > 0) {
            Text(`我的评分 ${col.rate}`)
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.bgm_star'))
          }

          if (col.totalEpisodes > 0) {
            Text(`进度 ${col.epStatus}/${col.totalEpisodes}`)
              .fontSize(11)
              .fontColor($r('app.color.bgm_blue'))
          }
        }
        .width('100%')

        if (col.comment.length > 0) {
          Text(col.comment)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }

        BgmScoreBadge({ score: col.score, rank: col.rank, compact: true })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding(this.session.settings.cardPadding())
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
    .id(`tl_col_${col.subjectId}`)
    .onClick(() => {
      this.openSubjectById(col.subjectId, col.displayTitle(this.session.settings.titleLanguage), col.coverUrl, `tl_col_${col.subjectId}`);
    })
  }

  build() {
    BgmImmersiveRefresh({
      refreshing: this.currentState().isRefreshing,
      topOffset: 8,
      onRefresh: () => {
        this.vm.refresh(this.statusIndex);
      }
    }) {
      List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
        ListItemGroup({ header: this.buildTopSpacer(), space: this.session.settings.listSpace() }) {
          if (this.currentState().errorMessage.length > 0 && this.currentState().items.length === 0) {
            ListItem() {
              Column() {
                Column() {
                  BgmErrorView({
                    message: this.currentState().errorMessage,
                    onRetry: () => {
                      this.vm.loadFeed(this.currentState(), false);
                    }
                  })
                }
                .width('100%')
                .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
          } else if ((this.currentState().isLoading || !this.currentState().initialized) && this.currentState().items.length === 0) {
            ListItem() {
              Column() {
                Column() {
                  BgmLoadingView({ message: '加载个人收藏档案…' })
                }
                .width('100%')
                .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
          } else if (this.currentState().items.length === 0) {
            ListItem() {
              Column() {
                Column() {
                  BgmEmptyView({
                    title: `暂无「${CollectionTypeCode.label(this.currentState().statusType)}」收藏`,
                    subtitle: '可在条目详情页标记收藏与评分'
                  })
                }
                .width('100%')
                .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
          } else {
            ForEach(this.currentState().items, (col: UserCollectionItem) => {
              ListItem() {
                this.buildCollectionRow(col)
              }
            }, (col: UserCollectionItem) => `mc_${this.currentState().subjectType}_${this.currentState().statusType}_${col.subjectId}_${col.epStatus}`)
          }
        }
      }
      .lanes(this.hasItems() && this.session.isContentWide() ? 2 : 1, 12)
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
        if (this.vm.mineStatusIndex !== this.statusIndex) {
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
export struct TimelineTabView {
  @Param vm: TimelineViewModel = new TimelineViewModel();
  @Param scrollers: Scroller[] = [];
  @Param topContentOffset: number = 80;
  @Event onOpenSubject: (subject: SubjectItem, cardId: string) => void = () => {};
  @Event onOpenSettings: () => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  private swiperController: SwiperController = new SwiperController();
  private readonly fallbackScroller: Scroller = new Scroller();
  private scrollDetector: ScrollHideDetector = new ScrollHideDetector();
  private lastSwiperIndex: number = 0;
  private statusLabels: string[] = [];
  private typeSelectOptions: SelectOption[] = [];

  aboutToAppear(): void {
    this.buildStableOptions();
    this.vm.ensureLoaded();
    this.lastSwiperIndex = this.vm.mineStatusIndex;
  }

  private buildStableOptions(): void {
    const labels: string[] = [];
    for (let i: number = 0; i < this.vm.mineStatusOptions.length; i++) {
      labels.push(this.vm.mineStatusOptions[i].label);
    }
    this.statusLabels = labels;

    const opts: SelectOption[] = [];
    for (let i: number = 0; i < this.vm.mineSubjectTypeOptions.length; i++) {
      opts.push({ value: this.vm.mineSubjectTypeOptions[i].label });
    }
    this.typeSelectOptions = opts;
  }

  @Monitor('vm.mineStatusIndex')
  onStatusIndexChanged(): void {
    if (!this.session.isLoggedIn) {
      return;
    }
    const targetIdx: number = this.vm.mineStatusIndex;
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

  private currentSubjectTypeLabel(): string {
    const idx: number = this.vm.mineSubjectTypeIndex;
    if (idx >= 0 && idx < this.vm.mineSubjectTypeOptions.length) {
      return this.vm.mineSubjectTypeOptions[idx].label;
    }
    return '动画';
  }

  private openSubjectById(subjectId: number, title: string, cover: string, cardId: string): void {
    if (subjectId <= 0) {
      return;
    }
    const stub: SubjectItem = new SubjectItem();
    stub.id = subjectId;
    stub.nameCn = title;
    stub.coverUrl = cover;
    this.onOpenSubject(stub, cardId);
  }

  private useCompactBannerHeader(): boolean {
    return this.session.isShortHeight() || this.session.isContentWide();
  }

  private profileActionLabel(): string {
    if (this.session.isLoggedIn) {
      return this.session.isContentWide() ? '账号与应用设置' : '应用设置';
    }
    return this.session.isContentWide() ? '绑定 Access Token' : '绑定 Token';
  }

  private shouldStackFilterBar(): boolean {
    if (this.session.contentWidthVp < 360) {
      return true;
    }
    if (this.session.settings.densityMode === 'comfortable' && this.session.contentWidthVp < 390) {
      return true;
    }
    return false;
  }

  private isTightFilterRow(): boolean {
    return this.session.contentWidthVp < 365;
  }

  private shouldCapSegmentWidth(): boolean {
    return this.session.contentWidthVp >= 720;
  }

  private hasLocalRecords(): boolean {
    return this.vm.localTrackedRecords.length > 0;
  }

  @Builder
  private buildProfileHeader() {
    if (this.useCompactBannerHeader()) {
      Row({ space: this.session.isShortHeight() ? 10 : 14 }) {
        if (this.session.isLoggedIn && this.session.currentUser.avatarUrl.length > 0) {
          BgmNetworkImage({
            imgUrl: this.session.currentUser.avatarUrl,
            imgWidth: this.session.isShortHeight() ? 44 : 52,
            imgHeight: this.session.isShortHeight() ? 44 : 52,
            imgRadius: this.session.isShortHeight() ? 22 : 26,
            fallbackIcon: $r('sys.symbol.person_fill'),
            fallbackIconSize: this.session.isShortHeight() ? 20 : 22
          })
        } else {
          BgmAppIcon({
            iconSize: this.session.isShortHeight() ? 44 : 52,
            iconRadius: this.session.isShortHeight() ? 12 : 15
          })
        }

        Column({ space: 2 }) {
          Text(this.session.isLoggedIn ? this.session.currentUser.displayName() : '我的 Bangumi 时光机')
            .fontSize(this.session.isShortHeight() ? 15 : 17)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.session.isLoggedIn) {
            Text(`@${this.session.currentUser.username} · UID ${this.session.currentUser.id}`)
              .fontSize(this.session.isShortHeight() ? 11 : 12)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            if (!this.session.isShortHeight() && this.session.currentUser.sign.length > 0) {
              Text(this.session.currentUser.sign)
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
          } else {
            Text(`本地已追 ${this.vm.localTrackedCount} 部 · 已点亮 ${this.vm.localWatchedEpCount} 话`)
              .fontSize(this.session.isShortHeight() ? 11 : 12)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Button(this.profileActionLabel(), {
          type: ButtonType.Capsule,
          buttonStyle: this.session.isLoggedIn ? ButtonStyleMode.NORMAL : ButtonStyleMode.EMPHASIZED
        })
          .height(this.session.isShortHeight() ? 34 : 38)
          .fontSize(this.session.isShortHeight() ? 12 : 13)
          .fontWeight(FontWeight.Medium)
          .padding({
            left: this.session.isShortHeight() ? 12 : 16,
            right: this.session.isShortHeight() ? 12 : 16
          })
          .onClick(() => {
            this.onOpenSettings();
          })
      }
      .width('100%')
      .padding({
        left: this.session.isShortHeight() ? 14 : 16,
        right: this.session.isShortHeight() ? 14 : 16,
        top: this.session.isShortHeight() ? 10 : 14,
        bottom: this.session.isShortHeight() ? 10 : 14
      })
      .backgroundColor($r('app.color.bg_surface'))
      .borderRadius(DesignTokens.RADIUS_MD)
      .alignItems(VerticalAlign.Center)
    } else {
      Column({ space: 14 }) {
        Row({ space: 14 }) {
          if (this.session.isLoggedIn && this.session.currentUser.avatarUrl.length > 0) {
            BgmNetworkImage({
              imgUrl: this.session.currentUser.avatarUrl,
              imgWidth: 62,
              imgHeight: 62,
              imgRadius: 31,
              fallbackIcon: $r('sys.symbol.person_fill'),
              fallbackIconSize: 24
            })
          } else {
            BgmAppIcon({ iconSize: 62, iconRadius: 18 })
          }

          Column({ space: 4 }) {
            Text(this.session.isLoggedIn ? this.session.currentUser.displayName() : '我的 Bangumi 时光机')
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            if (this.session.isLoggedIn) {
              Text(`@${this.session.currentUser.username} · UID ${this.session.currentUser.id}`)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
              if (this.session.currentUser.sign.length > 0) {
                Text(this.session.currentUser.sign)
                  .fontSize(12)
                  .fontColor($r('app.color.text_tertiary'))
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
            } else {
              Text(`本地已追 ${this.vm.localTrackedCount} 部 · 已点亮 ${this.vm.localWatchedEpCount} 话`)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
            }
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')

        Button(this.session.isLoggedIn ? '账号与应用设置' : '前往设置绑定 Access Token', {
          type: ButtonType.Capsule,
          buttonStyle: this.session.isLoggedIn ? ButtonStyleMode.NORMAL : ButtonStyleMode.EMPHASIZED
        })
          .width('100%')
          .height(42)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .onClick(() => {
            this.onOpenSettings();
          })
      }
      .width('100%')
      .padding(16)
      .backgroundColor($r('app.color.bg_surface'))
      .borderRadius(DesignTokens.RADIUS_MD)
    }
  }

  @Builder
  private buildTypeSelect() {
    Select(this.typeSelectOptions)
      .selected(this.vm.mineSubjectTypeIndex)
      .value(this.currentSubjectTypeLabel())
      .controlSize(ControlSize.SMALL)
      .font({
        size: this.isTightFilterRow() && !this.shouldStackFilterBar() ? 12 : 13,
        weight: FontWeight.Medium
      })
      .fontColor($r('app.color.text_primary'))
      .selectedOptionFont({ size: 14, weight: FontWeight.Medium })
      .selectedOptionFontColor(this.session.accentStrongColor())
      .selectedOptionBgColor(this.session.accentSoftColor())
      .optionFont({ size: 14, weight: FontWeight.Regular })
      .optionFontColor($r('app.color.text_primary'))
      .arrowPosition(ArrowPosition.END)
      .menuAlign(MenuAlignType.START, { dx: 0, dy: 8 })
      .systemMaterial(ImmersiveHelper.buildSelectButtonMaterial(this.session.settings.materialStyle))
      .menuSystemMaterial(ImmersiveHelper.buildSelectMenuMaterial(this.session.settings.materialStyle))
      .onSelect((idx: number) => {
        this.vm.selectMineSubjectTypeByIndex(idx);
      })
  }

  @Builder
  private buildStatusSegmentControl() {
    BgmNativeSegmentControl({
      labels: this.statusLabels,
      selectedIndex: this.vm.mineStatusIndex,
      onSelectIndex: (idx: number) => {
        this.vm.selectMineStatusByIndex(idx);
      }
    })
  }

  @Builder
  private buildLocalArchiveHeader() {
    SubHeaderV2({
      title: new SubHeaderV2Title({
        primaryTitle: '本地追番档案',
        secondaryTitle: `共 ${this.vm.localTrackedRecords.length} 部`
      })
    })
  }

  @Builder
  private buildLocalArchiveRow(rec: LocalTrackedRecord) {
    Row({ space: 12 }) {
      BgmNetworkImage({
        imgUrl: rec.coverUrl,
        imgWidth: 54,
        imgHeight: 76,
        imgRadius: DesignTokens.RADIUS_SM,
        fallbackIcon: $r('sys.symbol.picture'),
        fallbackIconSize: 18
      })

      Column({ space: 6 }) {
        Text(this.session.settings.formatTitle(rec.nameCn, rec.name))
          .fontSize(this.session.settings.scaledFont(14))
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Row({ space: 8 }) {
          Text(`已看 ${rec.watchedEpIds.length} / ${rec.totalEpisodes} 话`)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.bgm_blue'))
          if (rec.wishEpIds.length > 0) {
            Text(`想看 ${rec.wishEpIds.length}`)
              .fontSize(11)
              .fontColor($r('app.color.ep_queue_text'))
          }
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(15)
        .fontColor([$r('app.color.text_tertiary')])
    }
    .width('100%')
    .padding(this.session.settings.cardPadding())
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
    .id(`tl_loc_${rec.subjectId}`)
    .onClick(() => {
      this.openSubjectById(rec.subjectId, this.session.settings.formatTitle(rec.nameCn, rec.name), rec.coverUrl, `tl_loc_${rec.subjectId}`);
    })
  }

  build() {
    Column({ space: 0 }) {
      Column() {
        this.buildProfileHeader()
      }
      .width('100%')
      .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_GRID })
      .padding({
        top: this.topContentOffset + (this.session.isShortHeight() ? 4 : 8),
        left: DesignTokens.pageMargin(this.session.contentBreakpoint),
        right: DesignTokens.pageMargin(this.session.contentBreakpoint),
        bottom: this.session.isShortHeight() ? 4 : 6
      })

      if (this.session.isLoggedIn && this.session.currentUser.username.length > 0) {
        if (this.shouldStackFilterBar()) {
          Column({ space: 6 }) {
            Row() {
              this.buildTypeSelect()
              Blank()
            }
            .width('100%')

            Row() {
              this.buildStatusSegmentControl()
            }
            .width('100%')
          }
          .width('100%')
          .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_GRID })
          .padding({
            left: DesignTokens.pageMargin(this.session.contentBreakpoint),
            right: DesignTokens.pageMargin(this.session.contentBreakpoint),
            top: 2,
            bottom: 4
          })
        } else {
          Row({ space: this.isTightFilterRow() ? 4 : (this.session.isContentWide() ? 10 : 6) }) {
            this.buildTypeSelect()

            if (this.shouldCapSegmentWidth()) {
              Row() {
                this.buildStatusSegmentControl()
              }
              .width(520)
              Blank()
            } else {
              Row() {
                this.buildStatusSegmentControl()
              }
              .layoutWeight(1)
            }
          }
          .width('100%')
          .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_GRID })
          .padding({
            left: DesignTokens.pageMargin(this.session.contentBreakpoint),
            right: DesignTokens.pageMargin(this.session.contentBreakpoint),
            top: 2,
            bottom: 4
          })
          .alignItems(VerticalAlign.Center)
        }

        Swiper(this.swiperController) {
          ForEach(this.vm.mineStatusOptions, (opt: FilterOption, idx: number) => {
            TimelineStatusPage({
              vm: this.vm,
              statusIndex: idx,
              scroller: this.scrollerFor(idx),
              onOpenSubject: (s: SubjectItem, cardId: string) => {
                this.onOpenSubject(s, cardId);
              }
            })
          }, (opt: FilterOption) => `tl_status_${opt.key}`)
        }
        .index(this.vm.mineStatusIndex)
        .loop(false)
        .indicator(false)
        .cachedCount(1)
        .duration(240)
        .curve(Curve.EaseOut)
        .clip(true)
        .width('100%')
        .layoutWeight(1)
        .onChange((index: number) => {
          this.lastSwiperIndex = index;
          this.vm.selectMineStatusByIndex(index);
        })
      } else {
        Column() {
          BgmImmersiveRefresh({
            refreshing: this.vm.isRefreshingLocal,
            topOffset: 8,
            onRefresh: () => {
              this.vm.refresh();
            }
          }) {
            List({ space: this.session.settings.listSpace(), scroller: this.scrollerFor(0) }) {
              if (this.hasLocalRecords()) {
                ListItemGroup({ header: this.buildLocalArchiveHeader(), space: this.session.settings.listSpace() }) {
                  ForEach(this.vm.localTrackedRecords, (rec: LocalTrackedRecord) => {
                    ListItem() {
                      this.buildLocalArchiveRow(rec)
                    }
                  }, (rec: LocalTrackedRecord) => `loc_${rec.subjectId}_${rec.watchedEpIds.length}`)
                }
              } else {
                ListItem() {
                  Column() {
                    Column() {
                      BgmEmptyView({
                        title: '时光机档案等待开启',
                        subtitle: '可在「应用设置」中绑定 Bangumi Access Token 同步云端收藏与评分，或先在「发现 / 进度」中添加本地追番'
                      })
                    }
                    .width('100%')
                    .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
                  }
                  .width('100%')
                  .alignItems(HorizontalAlign.Center)
                }
              }
            }
            .lanes(this.hasLocalRecords() && this.session.isContentWide() ? 2 : 1, 12)
            .width('100%')
            .height('100%')
            .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_GRID })
            .padding({
              left: DesignTokens.pageMargin(this.session.contentBreakpoint),
              right: DesignTokens.pageMargin(this.session.contentBreakpoint)
            })
            .clip(true)
            .cachedCount(3, true)
            .contentEndOffset(DesignTokens.tabContentEndOffset(this.session.bottomAvoidHeight, this.session.hasBottomTabBar()))
            .scrollBar(BarState.Off)
            .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
            .onDidScroll((scrollOffset: number) => {
              const curY: number = this.scrollerFor(0).currentOffset()?.yOffset ?? 0;
              this.scrollDetector.onDidScroll(scrollOffset, curY, (hidden: boolean) => {
                this.session.setBarsHidden(hidden);
              });
            })
          }
        }
        .layoutWeight(1)
        .width('100%')
      }
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Center)
    .backgroundColor($r('app.color.bg_canvas'))
  }
}
