import { SymbolGlyphModifier } from '@kit.ArkUI';
import {
  BottomBuilderShowType,
  HdsAnimationMode,
  HdsNavigation,
  HdsNavigationMenuContentOptions,
  HdsNavigationTitleBarOptions,
  HdsNavigationTitleMode,
  HdsTabs,
  HdsTabsController,
  HideMode
} from '@kit.UIDesignKit';
import { FilterOption, RouteNames } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import {
  ChannelRouteParam,
  EpisodeDetailRouteParam,
  EpisodeItem,
  RakuenTopicItem,
  SubjectDetailRouteParam,
  SubjectItem,
  TopicDetailRouteParam
} from '../model/BangumiModels';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { LongTakeTransitionManager } from '../utils/LongTakeTransition';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { DiscoverViewModel } from '../viewmodel/DiscoverViewModel';
import { TimeCapsuleViewModel } from '../viewmodel/TimeCapsuleViewModel';
import { ProgressSubjectCardVM, ProgressViewModel } from '../viewmodel/ProgressViewModel';
import { RakuenViewModel } from '../viewmodel/RakuenViewModel';
import { TimelineViewModel } from '../viewmodel/TimelineViewModel';
import { BgmNativeChipBar } from '../views/components/CommonComponents';
import { DiscoverTabView } from '../views/DiscoverTabView';
import { TimeCapsuleTabView } from '../views/TimeCapsuleTabView';
import { ProgressTabView } from '../views/ProgressTabView';
import { RakuenTabView } from '../views/RakuenTabView';
import { TimelineTabView } from '../views/TimelineTabView';

@Entry
@ComponentV2
struct Index {
  private navStack: NavPathStack = new NavPathStack();
  private hdsTabsController: HdsTabsController = new HdsTabsController();
  private discoverScroller: Scroller = new Scroller();
  private capsuleScroller: Scroller = new Scroller();
  private progressScroller: Scroller = new Scroller();
  private rakuenScroller: Scroller = new Scroller();
  private timelineScroller: Scroller = new Scroller();

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  @Local currentTabIndex: number = 0;
  @Local isNavInteractive: boolean = true;

  private discoverVM: DiscoverViewModel = new DiscoverViewModel();
  private capsuleVM: TimeCapsuleViewModel = new TimeCapsuleViewModel();
  private progressVM: ProgressViewModel = new ProgressViewModel();
  private rakuenVM: RakuenViewModel = new RakuenViewModel();
  private timelineVM: TimelineViewModel = new TimelineViewModel();

  aboutToAppear(): void {
    const startTab: number = this.session.settings.rememberLastTab
      ? this.session.getLastTabIndex()
      : this.session.settings.defaultTabIndex;
    this.currentTabIndex = startTab >= 0 && startTab <= 4 ? startTab : 0;
    this.loadTabData(this.currentTabIndex);
  }

  @Monitor('session.barsHidden')
  onBarsHiddenChange(): void {
    if (this.session.isWideScreen()) {
      return;
    }
    try {
      if (this.session.barsHidden) {
        this.hdsTabsController.applyHideAnimation(HdsAnimationMode.SCROLL_ANIMATION);
      } else {
        this.hdsTabsController.applyShowAnimation(HdsAnimationMode.SCROLL_ANIMATION);
      }
    } catch (e) {
      // Ignore if controller is not mounted yet
    }
  }

  @Monitor('session.settingsVersion')
  onSettingsChanged(): void {
    this.discoverVM.reloadEnabledChannelsIfNeeded();
    this.progressVM.loadProgress(true);
    this.timelineVM.refreshLocalSummary();
  }

  private loadTabData(index: number): void {
    if (index === 0) {
      this.discoverVM.ensureLoaded();
    } else if (index === 1) {
      this.capsuleVM.ensureLoaded();
    } else if (index === 2) {
      this.progressVM.ensureLoaded();
    } else if (index === 3) {
      this.rakuenVM.ensureLoaded();
    } else if (index === 4) {
      this.timelineVM.ensureLoaded();
    }
  }

  private openSubjectDetail(subject: SubjectItem, sourceCardId: string = '', radiusVp: number = DesignTokens.RADIUS_MD): void {
    this.session.setBarsHidden(false);
    if (sourceCardId.length > 0) {
      LongTakeTransitionManager.getInstance().captureCardRect(this.getUIContext(), sourceCardId, radiusVp);
    } else {
      LongTakeTransitionManager.getInstance().clearPending();
    }
    const param: SubjectDetailRouteParam = {
      subjectId: subject.id,
      titleHint: subject.displayTitle(this.session.settings.titleLanguage),
      coverHint: subject.coverUrl,
      sourceCardId: sourceCardId
    };
    this.navStack.pushPathByName(RouteNames.SUBJECT_DETAIL, param);
  }

  private openSearch(): void {
    this.session.setBarsHidden(false);
    this.navStack.pushPathByName(RouteNames.SEARCH, null);
  }

  private openSettings(): void {
    this.session.setBarsHidden(false);
    this.navStack.pushPathByName(RouteNames.SETTINGS, null);
  }

  private openChannel(channelSlug: string): void {
    this.session.setBarsHidden(false);
    const param: ChannelRouteParam = {
      channelSlug: channelSlug
    };
    this.navStack.pushPathByName(RouteNames.CHANNEL, param);
  }

  private openBasicFunction(funcKey: string): void {
    this.session.setBarsHidden(false);
    if (funcKey === 'rank') {
      this.navStack.pushPathByName(RouteNames.RANK_LIST, null);
    } else if (funcKey === 'new_season') {
      this.navStack.pushPathByName(RouteNames.NEW_SEASON, null);
    } else if (funcKey === 'catalog') {
      this.navStack.pushPathByName(RouteNames.CATALOG_LIST, null);
    } else if (funcKey === 'yearbook') {
      this.navStack.pushPathByName(RouteNames.YEARBOOK, null);
    } else if (funcKey === 'tags') {
      this.navStack.pushPathByName(RouteNames.TAG_BROWSER, null);
    } else if (funcKey === 'blog') {
      this.navStack.pushPathByName(RouteNames.BLOG_LIST, null);
    } else if (funcKey === 'group') {
      this.navStack.pushPathByName(RouteNames.GROUP_LIST, null);
    } else if (funcKey === 'search') {
      this.openSearch();
    } else if (funcKey === 'rakuen') {
      this.switchTab(3);
    } else if (funcKey === 'timeline') {
      this.switchTab(4);
    }
  }

  private openTopicDetail(topic: RakuenTopicItem): void {
    this.session.setBarsHidden(false);
    const param: TopicDetailRouteParam = {
      topicId: topic.id,
      topicType: topic.topicType,
      titleHint: topic.title,
      sourceHint: topic.sourceName,
      webUrl: topic.webUrl
    };
    this.navStack.pushPathByName(RouteNames.TOPIC_DETAIL, param);
  }

  private openEpisodeDiscussion(card: ProgressSubjectCardVM, ep: EpisodeItem): void {
    this.session.setBarsHidden(false);
    const param: EpisodeDetailRouteParam = {
      episodeId: ep.id,
      subjectId: card.subjectId,
      subjectTitle: card.title,
      epNumberText: ep.displayNumber(),
      epTitleHint: ep.displayTitle(this.session.settings.titleLanguage)
    };
    this.navStack.pushPathByName(RouteNames.EPISODE_DETAIL, param);
  }

  private switchTab(index: number): void {
    this.currentTabIndex = index;
    this.session.saveLastTabIndex(index);
    this.session.setBarsHidden(false);
    if (this.navStack.size() > 0) {
      this.navStack.clear();
    }
    try {
      this.hdsTabsController.changeIndex(index);
    } catch (e) {
      // Ignore if side rail mode
    }
    this.loadTabData(index);
  }

  private optionLabels(options: FilterOption[]): string[] {
    const out: string[] = [];
    for (let i: number = 0; i < options.length; i++) {
      out.push(options[i].label);
    }
    return out;
  }

  private selectedIndexByKey(options: FilterOption[], key: string): number {
    for (let i: number = 0; i < options.length; i++) {
      if (options[i].key === key) {
        return i;
      }
    }
    return 0;
  }

  private selectedIndexByCode(options: FilterOption[], code: number): number {
    for (let i: number = 0; i < options.length; i++) {
      if (options[i].code === code) {
        return i;
      }
    }
    return 0;
  }

  private currentTitleText(): string {
    if (this.currentTabIndex === 0) {
      return '发现';
    }
    if (this.currentTabIndex === 1) {
      return '时间胶囊';
    }
    if (this.currentTabIndex === 2) {
      return '进度';
    }
    if (this.currentTabIndex === 3) {
      return '超展开';
    }
    return '时光机';
  }

  private currentSubtitleText(): string {
    if (this.currentTabIndex === 0) {
      return this.session.settings.siteDomain;
    }
    if (this.currentTabIndex === 1) {
      return '全站动态';
    }
    if (this.currentTabIndex === 2) {
      return this.session.isLoggedIn ? `云端同步 · ${this.session.currentUser.displayName()}` : '追番格子工作台';
    }
    if (this.currentTabIndex === 3) {
      return this.session.settings.rakuenBlockedKeywords.length > 0
        ? `Rakuen · 已屏蔽 ${this.session.settings.rakuenBlockedKeywords.length} 词`
        : 'Rakuen';
    }
    return '我的档案';
  }

  private buildTitleMenus(): HdsNavigationMenuContentOptions {
    if (this.currentTabIndex === 0) {
      return {
        value: [
          {
            content: {
              label: '搜索',
              icon: $r('sys.symbol.magnifyingglass'),
              action: () => {
                this.openSearch();
              }
            }
          },
          {
            content: {
              label: '刷新',
              icon: $r('sys.symbol.arrow_clockwise'),
              action: () => {
                this.discoverVM.refreshAll();
              }
            }
          }
        ]
      };
    }
    if (this.currentTabIndex === 4) {
      return {
        value: [
          {
            content: {
              label: '设置',
              icon: $r('sys.symbol.gearshape'),
              action: () => {
                this.openSettings();
              }
            }
          },
          {
            content: {
              label: '刷新',
              icon: $r('sys.symbol.arrow_clockwise'),
              action: () => {
                this.timelineVM.refresh();
              }
            }
          }
        ]
      };
    }
    return {
      value: [
        {
          content: {
            label: '刷新',
            icon: $r('sys.symbol.arrow_clockwise'),
            action: () => {
              if (this.currentTabIndex === 1) {
                this.capsuleVM.refresh();
              } else if (this.currentTabIndex === 2) {
                this.progressVM.refresh();
              } else if (this.currentTabIndex === 3) {
                this.rakuenVM.refresh();
              }
            }
          }
        }
      ]
    };
  }

  private hasBottomFilterBar(): boolean {
    if (this.currentTabIndex === 1 || this.currentTabIndex === 3) {
      return true;
    }
    if (this.currentTabIndex === 2 && this.session.isLoggedIn) {
      return true;
    }
    return false;
  }

  @Builder
  private buildTitleBottomFilterBar() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        if (this.currentTabIndex === 1) {
          BgmNativeChipBar({
            labels: this.optionLabels(this.capsuleVM.filterOptions),
            selectedIndex: this.selectedIndexByKey(this.capsuleVM.filterOptions, this.capsuleVM.selectedCategory),
            inTitleBar: true,
            verticalPadding: 6,
            onSelectIndex: (idx: number) => {
              if (idx >= 0 && idx < this.capsuleVM.filterOptions.length) {
                this.capsuleVM.selectCategory(this.capsuleVM.filterOptions[idx].key);
              }
            }
          })
        } else if (this.currentTabIndex === 2 && this.session.isLoggedIn) {
          BgmNativeChipBar({
            labels: this.optionLabels(this.progressVM.filterOptions),
            selectedIndex: this.selectedIndexByCode(this.progressVM.filterOptions, this.progressVM.selectedFilterType),
            inTitleBar: true,
            verticalPadding: 6,
            onSelectIndex: (idx: number) => {
              if (idx >= 0 && idx < this.progressVM.filterOptions.length) {
                this.progressVM.selectFilter(this.progressVM.filterOptions[idx].code);
              }
            }
          })
        } else if (this.currentTabIndex === 3) {
          BgmNativeChipBar({
            labels: this.optionLabels(this.rakuenVM.channelOptions),
            selectedIndex: this.selectedIndexByKey(this.rakuenVM.channelOptions, this.rakuenVM.selectedChannel),
            inTitleBar: true,
            verticalPadding: 6,
            onSelectIndex: (idx: number) => {
              if (idx >= 0 && idx < this.rakuenVM.channelOptions.length) {
                this.rakuenVM.selectChannel(this.rakuenVM.channelOptions[idx].key);
              }
            }
          })
        }
      }
      .width('100%')
      .height(48)
      .justifyContent(FlexAlign.Center)
    }
    .width('100%')
    .height('100%')
    .clip(true)
  }

  private buildCurrentTitleBarOptions(): HdsNavigationTitleBarOptions {
    const opts: HdsNavigationTitleBarOptions = {
      enableComponentSafeArea: false,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: this.currentTitleText(),
          subTitle: this.currentSubtitleText()
        },
        menu: this.buildTitleMenus(),
        bottomBuilder: this.hasBottomFilterBar()
          ? {
            builder: (): void => this.buildTitleBottomFilterBar(),
            height: 48,
            showType: BottomBuilderShowType.DIRECTLY_SHOW
          }
          : undefined
      }
    };
    return opts;
  }

  private makeBottomTabStyle(normalRes: Resource, selectedRes: Resource, title: string): BottomTabBarStyle {
    const activeHex: string = this.session.accentStrongColor();
    const sym: TabBarSymbol = {
      normal: new SymbolGlyphModifier(normalRes)
        .fontSize(22)
        .fontColor([$r('app.color.text_tertiary')]),
      selected: new SymbolGlyphModifier(selectedRes)
        .fontSize(22)
        .fontColor([activeHex])
    };
    return BottomTabBarStyle.of(sym, title)
      .labelStyle({
        selectedColor: activeHex,
        unselectedColor: $r('app.color.text_tertiary')
      });
  }

  @Builder
  private buildSideRailButton(index: number, title: string, normalSymbol: Resource, activeSymbol: Resource) {
    if (this.session.isLargeScreen()) {
      Row({ space: 10 }) {
        SymbolGlyph(this.currentTabIndex === index ? activeSymbol : normalSymbol)
          .fontSize(20)
          .fontColor([this.currentTabIndex === index ? this.session.accentStrongColor() : $r('app.color.text_secondary')])
        Text(title)
          .fontSize(14)
          .fontWeight(this.currentTabIndex === index ? FontWeight.Bold : FontWeight.Medium)
          .fontColor(this.currentTabIndex === index ? this.session.accentStrongColor() : $r('app.color.text_secondary'))
      }
      .width('100%')
      .height(44)
      .padding({ left: 14, right: 14 })
      .backgroundColor(this.currentTabIndex === index ? this.session.accentSoftColor() : Color.Transparent)
      .borderRadius(DesignTokens.RADIUS_SM)
      .alignItems(VerticalAlign.Center)
      .onClick(() => {
        this.switchTab(index);
      })
    } else {
      Column({ space: 4 }) {
        SymbolGlyph(this.currentTabIndex === index ? activeSymbol : normalSymbol)
          .fontSize(22)
          .fontColor([this.currentTabIndex === index ? this.session.accentStrongColor() : $r('app.color.text_secondary')])
        Text(title)
          .fontSize(11)
          .fontWeight(this.currentTabIndex === index ? FontWeight.Bold : FontWeight.Regular)
          .fontColor(this.currentTabIndex === index ? this.session.accentStrongColor() : $r('app.color.text_secondary'))
      }
      .width(64)
      .height(54)
      .backgroundColor(this.currentTabIndex === index ? this.session.accentSoftColor() : Color.Transparent)
      .borderRadius(DesignTokens.RADIUS_SM)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .onClick(() => {
        this.switchTab(index);
      })
    }
  }

  @Builder
  private buildSideRail() {
    Column({ space: 8 }) {
      if (this.session.isLargeScreen()) {
        Row({ space: 10 }) {
          Image($r('app.media.icon'))
            .width(34)
            .height(34)
            .borderRadius(9)
            .objectFit(ImageFit.Cover)
          Column({ space: 1 }) {
            Text('BangumiArk')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
            Text('番组计划')
              .fontSize(11)
              .fontColor(this.session.accentStrongColor())
          }
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding({ left: 8, right: 8, bottom: 14 })
      } else {
        Image($r('app.media.icon'))
          .width(38)
          .height(38)
          .borderRadius(11)
          .objectFit(ImageFit.Cover)
          .margin({ bottom: 12 })
      }

      this.buildSideRailButton(0, '发现', $r('sys.symbol.compass_circle'), $r('sys.symbol.compass_circle_fill'))
      this.buildSideRailButton(1, '时间胶囊', $r('sys.symbol.worldclock'), $r('sys.symbol.worldclock_fill'))
      this.buildSideRailButton(2, '进度', $r('sys.symbol.square_grid_2x2'), $r('sys.symbol.checkmark_circle_fill'))
      this.buildSideRailButton(3, '超展开', $r('sys.symbol.message'), $r('sys.symbol.message_fill'))
      this.buildSideRailButton(4, '时光机', $r('sys.symbol.clock'), $r('sys.symbol.clock_fill'))

      Blank()

      Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
        Row({ space: 6 }) {
          SymbolGlyph($r('sys.symbol.gearshape'))
            .fontSize(18)
            .fontColor([this.session.accentStrongColor()])
          if (this.session.isLargeScreen()) {
            Text('应用设置')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
          }
        }
      }
      .width(this.session.isLargeScreen() ? '100%' : 44)
      .height(42)
      .onClick(() => {
        this.openSettings();
      })
    }
    .width(this.session.isLargeScreen() ? 168 : 84)
    .height('100%')
    .padding({
      top: this.session.topAvoidHeight + 14,
      bottom: this.session.bottomAvoidHeight + 14,
      left: 10,
      right: 10
    })
    .backgroundColor($r('app.color.bg_surface'))
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  private buildPhoneFloatingTabs() {
    HdsTabs({
      barPosition: BarPosition.End,
      index: this.currentTabIndex,
      controller: this.hdsTabsController
    }) {
      TabContent() {
        DiscoverTabView({
          vm: this.discoverVM,
          scroller: this.discoverScroller,
          topContentOffset: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, false),
          onOpenSubject: (s: SubjectItem, cardId: string, radiusVp: number) => {
            this.openSubjectDetail(s, cardId, radiusVp);
          },
          onOpenSearch: () => {
            this.openSearch();
          },
          onOpenChannel: (slug: string) => {
            this.openChannel(slug);
          },
          onOpenBasicFunction: (funcKey: string) => {
            this.openBasicFunction(funcKey);
          }
        })
      }
      .tabBar(this.makeBottomTabStyle($r('sys.symbol.compass_circle'), $r('sys.symbol.compass_circle_fill'), '发现'))

      TabContent() {
        TimeCapsuleTabView({
          vm: this.capsuleVM,
          scroller: this.capsuleScroller,
          topContentOffset: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, true),
          onOpenSubject: (s: SubjectItem, cardId: string) => {
            this.openSubjectDetail(s, cardId, DesignTokens.RADIUS_SM);
          }
        })
      }
      .tabBar(this.makeBottomTabStyle($r('sys.symbol.worldclock'), $r('sys.symbol.worldclock_fill'), '时间胶囊'))

      TabContent() {
        ProgressTabView({
          vm: this.progressVM,
          scroller: this.progressScroller,
          topContentOffset: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, this.session.isLoggedIn),
          onOpenSubject: (s: SubjectItem, cardId: string) => {
            this.openSubjectDetail(s, cardId, DesignTokens.RADIUS_MD);
          },
          onOpenEpisodeDiscussion: (card: ProgressSubjectCardVM, ep: EpisodeItem) => {
            this.openEpisodeDiscussion(card, ep);
          }
        })
      }
      .tabBar(this.makeBottomTabStyle($r('sys.symbol.square_grid_2x2'), $r('sys.symbol.checkmark_circle_fill'), '进度'))

      TabContent() {
        RakuenTabView({
          vm: this.rakuenVM,
          scroller: this.rakuenScroller,
          topContentOffset: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, true),
          onOpenTopic: (t: RakuenTopicItem) => {
            this.openTopicDetail(t);
          }
        })
      }
      .tabBar(this.makeBottomTabStyle($r('sys.symbol.message'), $r('sys.symbol.message_fill'), '超展开'))

      TabContent() {
        TimelineTabView({
          vm: this.timelineVM,
          scroller: this.timelineScroller,
          topContentOffset: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, false),
          onOpenSubject: (s: SubjectItem, cardId: string) => {
            this.openSubjectDetail(s, cardId, DesignTokens.RADIUS_MD);
          },
          onOpenSettings: () => {
            this.openSettings();
          }
        })
      }
      .tabBar(this.makeBottomTabStyle($r('sys.symbol.clock'), $r('sys.symbol.clock_fill'), '时光机'))
    }
    .vertical(false)
    .barOverlap(true)
    .scrollable(false)
    .animationDuration(200)
    .clip(false)
    .barFloatingStyle({
      barBottomMargin: Math.max(DesignTokens.PAGE_MARGIN_BOTTOM, this.session.bottomAvoidHeight + DesignTokens.SPACE_SM),
      systemMaterialEffect: ImmersiveHelper.buildHdsMaterialEffect(this.session.settings.materialStyle)
    })
    .onChange((index: number) => {
      this.currentTabIndex = index;
      this.session.setBarsHidden(false);
      this.loadTabData(index);
    })
    .width('100%')
    .height('100%')
  }

  @Builder
  private buildWideScreenTabBody() {
    Stack() {
      if (this.currentTabIndex === 0) {
        DiscoverTabView({
          vm: this.discoverVM,
          scroller: this.discoverScroller,
          topContentOffset: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, false),
          onOpenSubject: (s: SubjectItem, cardId: string, radiusVp: number) => {
            this.openSubjectDetail(s, cardId, radiusVp);
          },
          onOpenSearch: () => {
            this.openSearch();
          },
          onOpenChannel: (slug: string) => {
            this.openChannel(slug);
          },
          onOpenBasicFunction: (funcKey: string) => {
            this.openBasicFunction(funcKey);
          }
        })
      } else if (this.currentTabIndex === 1) {
        TimeCapsuleTabView({
          vm: this.capsuleVM,
          scroller: this.capsuleScroller,
          topContentOffset: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, true),
          onOpenSubject: (s: SubjectItem, cardId: string) => {
            this.openSubjectDetail(s, cardId, DesignTokens.RADIUS_SM);
          }
        })
      } else if (this.currentTabIndex === 2) {
        ProgressTabView({
          vm: this.progressVM,
          scroller: this.progressScroller,
          topContentOffset: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, this.session.isLoggedIn),
          onOpenSubject: (s: SubjectItem, cardId: string) => {
            this.openSubjectDetail(s, cardId, DesignTokens.RADIUS_MD);
          },
          onOpenEpisodeDiscussion: (card: ProgressSubjectCardVM, ep: EpisodeItem) => {
            this.openEpisodeDiscussion(card, ep);
          }
        })
      } else if (this.currentTabIndex === 3) {
        RakuenTabView({
          vm: this.rakuenVM,
          scroller: this.rakuenScroller,
          topContentOffset: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, true),
          onOpenTopic: (t: RakuenTopicItem) => {
            this.openTopicDetail(t);
          }
        })
      } else {
        TimelineTabView({
          vm: this.timelineVM,
          scroller: this.timelineScroller,
          topContentOffset: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, false),
          onOpenSubject: (s: SubjectItem, cardId: string) => {
            this.openSubjectDetail(s, cardId, DesignTokens.RADIUS_MD);
          },
          onOpenSettings: () => {
            this.openSettings();
          }
        })
      }
    }
    .width('100%')
    .height('100%')
    .clip(false)
    .backgroundColor($r('app.color.bg_canvas'))
  }

  build() {
    WithTheme({ theme: this.session.activeCustomTheme }) {
      Row() {
        if (this.session.isWideScreen()) {
          this.buildSideRail()
          Divider()
            .vertical(true)
            .strokeWidth(0.5)
            .color($r('app.color.border_subtle'))
        }

        HdsNavigation(this.navStack) {
          if (this.session.isWideScreen()) {
            this.buildWideScreenTabBody()
          } else {
            this.buildPhoneFloatingTabs()
          }
        }
        .mode(NavigationMode.Stack)
        .titleMode(HdsNavigationTitleMode.MINI)
        .hideBackButton(true)
        .hideToolBar(true)
        .titleBar(this.buildCurrentTitleBarOptions())
        .bindToScrollable([
          this.discoverScroller,
          this.capsuleScroller,
          this.progressScroller,
          this.rakuenScroller,
          this.timelineScroller
        ])
        .dynamicHideTitleBar({
          hideTitleArea: this.session.settings.autoHideBarsOnScroll,
          hideBottomBuilder: this.session.settings.autoHideBarsOnScroll,
          hideStatusBar: false,
          mode: HideMode.SCROLL_UP,
          hideOffset: 0,
          hideRatio: 1.0
        })
        .withTheme({ enableThemeColorMode: true })
        .enabled(this.isNavInteractive)
        .onAreaChange((_oldArea: Area, newArea: Area) => {
          const originX: number = typeof newArea.globalPosition.x === 'number' ? newArea.globalPosition.x : 0;
          const originY: number = typeof newArea.globalPosition.y === 'number' ? newArea.globalPosition.y : 0;
          LongTakeTransitionManager.getInstance().updateHostOrigin(originX, originY);
        })
        .customNavContentTransition((from: NavContentInfo, to: NavContentInfo, operation: NavigationOperation) => {
          return LongTakeTransitionManager.getInstance().createCustomTransition(
            from,
            to,
            operation,
            this.getUIContext(),
            () => {
              this.isNavInteractive = false;
            },
            () => {
              this.isNavInteractive = true;
            },
            this.session.settings.reduceMotion
          );
        })
        .layoutWeight(1)
        .height('100%')
        .backgroundColor($r('app.color.bg_canvas'))
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_canvas'))
    }
  }
}
