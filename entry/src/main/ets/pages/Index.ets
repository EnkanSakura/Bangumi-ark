import { SymbolGlyphModifier, uiMaterial } from '@kit.ArkUI';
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
  BlogDetailRouteParam,
  CAPSULE_CATEGORY_OPTIONS,
  CapsuleScope,
  CatalogDetailRouteParam,
  ChannelRouteParam,
  CharacterDetailRouteParam,
  EpisodeDetailRouteParam,
  EpisodeItem,
  GroupDetailRouteParam,
  PersonDetailRouteParam,
  RakuenTopicItem,
  SubjectDetailRouteParam,
  SubjectItem,
  TimelineEventItem,
  TimelineTargetItem,
  TopicDetailRouteParam
} from '../model/BangumiModels';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { LongTakeTransitionManager } from '../utils/LongTakeTransition';
import { QuietStartUpdateService } from '../utils/QuietStartUpdateService';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { DiscoverViewModel } from '../viewmodel/DiscoverViewModel';
import { TimeCapsuleViewModel } from '../viewmodel/TimeCapsuleViewModel';
import { ProgressSubjectCardVM, ProgressViewModel } from '../viewmodel/ProgressViewModel';
import { RakuenViewModel } from '../viewmodel/RakuenViewModel';
import { TimelineViewModel } from '../viewmodel/TimelineViewModel';
import { BgmNativeChipBar } from '../views/components/CommonComponents';
import { DiscoverTabView } from '../views/DiscoverTabView';
import { TimeCapsuleTabView, buildSubjectStubFromTarget } from '../views/TimeCapsuleTabView';
import { ProgressTabView } from '../views/ProgressTabView';
import { RakuenTabView } from '../views/RakuenTabView';
import { TimelineTabView } from '../views/TimelineTabView';
import { BgmAppIcon } from '../views/components/CommonComponents';

function createScrollers(count: number): Scroller[] {
  const out: Scroller[] = [];
  for (let i: number = 0; i < count; i++) {
    out.push(new Scroller());
  }
  return out;
}

function buildCapsuleCategoryLabels(): string[] {
  const out: string[] = [];
  for (let i: number = 0; i < CAPSULE_CATEGORY_OPTIONS.length; i++) {
    out.push(CAPSULE_CATEGORY_OPTIONS[i].label);
  }
  return out;
}

function buildOptionLabels(options: FilterOption[]): string[] {
  const out: string[] = [];
  for (let i: number = 0; i < options.length; i++) {
    out.push(options[i].label);
  }
  return out;
}

@Entry
@ComponentV2
struct Index {
  private navStack: NavPathStack = new NavPathStack();
  private hdsTabsController: HdsTabsController = new HdsTabsController();
  private discoverScroller: Scroller = new Scroller();
  private capsuleScrollers: Scroller[] = createScrollers(CAPSULE_CATEGORY_OPTIONS.length);
  private progressScrollers: Scroller[] = createScrollers(3);
  private rakuenScrollers: Scroller[] = createScrollers(5);
  private timelineScrollers: Scroller[] = createScrollers(5);
  private boundScrollers: Scroller[] = [];

  private readonly capsuleCategoryLabels: string[] = buildCapsuleCategoryLabels();
  private readonly capsuleScopeSelectOptions: SelectOption[] = [
    { value: '全站' },
    { value: '好友' },
    { value: '自己' }
  ];
  private progressFilterLabels: string[] = [];
  private rakuenChannelLabels: string[] = [];

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  @Local currentTabIndex: number = 0;
  @Local isNavInteractive: boolean = true;
  @Local navStackDepth: number = 0;
  @Local titleBarResetPulse: boolean = false;
  private titleBarResetTimer: number = -1;

  private discoverVM: DiscoverViewModel = new DiscoverViewModel();
  private capsuleVM: TimeCapsuleViewModel = new TimeCapsuleViewModel();
  private progressVM: ProgressViewModel = new ProgressViewModel();
  private rakuenVM: RakuenViewModel = new RakuenViewModel();
  private timelineVM: TimelineViewModel = new TimelineViewModel();

  private buildBoundScrollers(): Scroller[] {
    const out: Scroller[] = [this.discoverScroller];
    for (let i: number = 0; i < this.capsuleScrollers.length; i++) {
      out.push(this.capsuleScrollers[i]);
    }
    for (let i: number = 0; i < this.progressScrollers.length; i++) {
      out.push(this.progressScrollers[i]);
    }
    for (let i: number = 0; i < this.rakuenScrollers.length; i++) {
      out.push(this.rakuenScrollers[i]);
    }
    for (let i: number = 0; i < this.timelineScrollers.length; i++) {
      out.push(this.timelineScrollers[i]);
    }
    return out;
  }

  aboutToAppear(): void {
    this.progressFilterLabels = buildOptionLabels(this.progressVM.filterOptions);
    this.rakuenChannelLabels = buildOptionLabels(this.rakuenVM.channelOptions);
    this.boundScrollers = this.buildBoundScrollers();
    this.navStack.setInterception({
      willShow: (_from: NavDestinationContext | NavBar, to: NavDestinationContext | NavBar,
        _operation: NavigationOperation, _isAnimated: boolean) => {
        const nextDepth: number = to === 'navBar' ? 0 : Math.max(1, this.navStack.size());
        this.updateNavStackDepth(nextDepth);
      },
      didShow: (_from: NavDestinationContext | NavBar, to: NavDestinationContext | NavBar,
        _operation: NavigationOperation, _isAnimated: boolean) => {
        const committedDepth: number = to === 'navBar' ? 0 : this.navStack.size();
        this.updateNavStackDepth(committedDepth);
      }
    });
    const startTab: number = this.session.settings.rememberLastTab
      ? this.session.getLastTabIndex()
      : this.session.settings.defaultTabIndex;
    this.currentTabIndex = startTab >= 0 && startTab <= 4 ? startTab : 0;
    this.loadTabData(this.currentTabIndex);
  }

  onPageShow(): void {
    QuietStartUpdateService.checkOnStartup(this.getUIContext(), this.session.accentStrongColor());
  }

  onPageHide(): void {
    QuietStartUpdateService.cancelStartup();
  }

  aboutToDisappear(): void {
    if (this.titleBarResetTimer >= 0) {
      clearTimeout(this.titleBarResetTimer);
      this.titleBarResetTimer = -1;
    }
  }

  private showSideRail(): boolean {
    return !this.session.hasBottomTabBar() && this.navStackDepth === 0;
  }

  private shouldEnableDynamicHide(): boolean {
    return !this.titleBarResetPulse &&
      this.session.settings.autoHideBarsOnScroll &&
      this.currentTabIndex !== 4;
  }

  private updateNavStackDepth(depth: number): void {
    const normalized: number = depth > 0 ? depth : 0;
    const prev: number = this.navStackDepth;
    if (prev !== normalized) {
      this.navStackDepth = normalized;
    }
    if (prev > 0 && normalized === 0) {
      this.resetTitleBarAndBars();
    }
  }

  private resetTitleBarAndBars(): void {
    this.session.setBarsHidden(false);
    if (this.session.hasBottomTabBar()) {
      try {
        this.hdsTabsController.applyShowAnimation(HdsAnimationMode.SCROLL_ANIMATION);
      } catch (e) {
        // Ignore if HdsTabs is not mounted yet
      }
    }
    if (this.titleBarResetTimer >= 0) {
      clearTimeout(this.titleBarResetTimer);
      this.titleBarResetTimer = -1;
    }
    this.titleBarResetPulse = true;
    this.titleBarResetTimer = setTimeout(() => {
      this.titleBarResetTimer = -1;
      this.titleBarResetPulse = false;
    }, 80);
  }

  private buildSideRailMaterial(): uiMaterial.Material | undefined {
    const styleKey: string = this.session.settings.materialStyle;
    if (styleKey === 'off') {
      return undefined;
    }
    let style: uiMaterial.ImmersiveStyle = uiMaterial.ImmersiveStyle.THIN;
    if (styleKey === 'ultra_thin') {
      style = uiMaterial.ImmersiveStyle.ULTRA_THIN;
    } else if (styleKey === 'regular') {
      style = uiMaterial.ImmersiveStyle.REGULAR;
    }
    try {
      return new uiMaterial.ImmersiveMaterial({
        style: style,
        applyShadow: false,
        interactive: false
      });
    } catch (e) {
      return undefined;
    }
  }

  @Monitor('session.barsHidden')
  onBarsHiddenChange(): void {
    if (!this.session.hasBottomTabBar()) {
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

  @Monitor('session.windowBreakpoint')
  onWindowBreakpointChanged(): void {
    this.resetTitleBarAndBars();
  }

  @Monitor('session.settingsVersion')
  onSettingsChanged(): void {
    this.discoverVM.reloadEnabledChannelsIfNeeded();
    this.progressVM.loadProgress(true);
    this.timelineVM.refreshLocalSummary();
    this.capsuleVM.onAuthStateChanged();
  }

  @Monitor('session.progressVersion')
  onProgressOrAuthChanged(): void {
    this.capsuleVM.onAuthStateChanged();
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

  private openCapsuleTarget(target: TimelineTargetItem, evt: TimelineEventItem, cardId: string): void {
    const k: string = target.kind;
    if (k === 'blog' && target.id > 0) {
      this.session.setBarsHidden(false);
      const param: BlogDetailRouteParam = {
        blogId: `${target.id}`,
        titleHint: target.title.length > 0 ? target.title : evt.actionText,
        authorHint: evt.userName,
        subjectIdHint: evt.subjectId > 0 ? evt.subjectId : 0,
        subjectTitleHint: evt.subjectTitle,
        webUrl: target.webUrl.length > 0 ? target.webUrl : (evt.webUrl ?? '')
      };
      this.navStack.pushPathByName(RouteNames.BLOG_DETAIL, param);
    } else if (k === 'topic' && target.id > 0) {
      this.session.setBarsHidden(false);
      const param: TopicDetailRouteParam = {
        topicId: `${target.id}`,
        topicType: target.topicType.length > 0 ? target.topicType : 'group',
        titleHint: target.title.length > 0 ? target.title : evt.actionText,
        sourceHint: target.subtitle.length > 0 ? target.subtitle : (evt.groupName ?? evt.subjectTitle),
        webUrl: target.webUrl.length > 0 ? target.webUrl : (evt.webUrl ?? '')
      };
      this.navStack.pushPathByName(RouteNames.TOPIC_DETAIL, param);
    } else if (k === 'character' && target.id > 0) {
      this.session.setBarsHidden(false);
      const param: CharacterDetailRouteParam = {
        characterId: target.id,
        nameHint: target.title.length > 0 ? target.title : evt.actionText,
        avatarHint: target.image
      };
      this.navStack.pushPathByName(RouteNames.CHARACTER_DETAIL, param);
    } else if (k === 'person' && target.id > 0) {
      this.session.setBarsHidden(false);
      const param: PersonDetailRouteParam = {
        personId: target.id,
        nameHint: target.title.length > 0 ? target.title : evt.actionText,
        avatarHint: target.image
      };
      this.navStack.pushPathByName(RouteNames.PERSON_DETAIL, param);
    } else if (k === 'catalog' && target.id > 0) {
      this.session.setBarsHidden(false);
      const param: CatalogDetailRouteParam = {
        catalogId: `${target.id}`,
        titleHint: target.title.length > 0 ? target.title : evt.actionText,
        authorHint: evt.userName,
        webUrl: target.webUrl.length > 0 ? target.webUrl : (evt.webUrl ?? '')
      };
      this.navStack.pushPathByName(RouteNames.CATALOG_DETAIL, param);
    } else if (k === 'group' && target.slug.trim().length > 0) {
      this.session.setBarsHidden(false);
      const param: GroupDetailRouteParam = {
        groupSlug: target.slug.trim(),
        nameHint: target.title.length > 0 ? target.title : evt.actionText,
        iconHint: target.image,
        memberHint: '',
        webUrl: target.webUrl.length > 0 ? target.webUrl : (evt.webUrl ?? '')
      };
      this.navStack.pushPathByName(RouteNames.GROUP_DETAIL, param);
    } else if (k === 'subject' && target.id > 0) {
      this.openSubjectDetail(buildSubjectStubFromTarget(target), cardId, DesignTokens.RADIUS_SM);
    }
  }

  private openWebLogin(): void {
    this.session.setBarsHidden(false);
    this.navStack.pushPathByName(RouteNames.WEB_LOGIN, null);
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
    if (this.navStack.size() > 0) {
      this.navStack.clear();
    }
    this.updateNavStackDepth(0);
    this.resetTitleBarAndBars();
    if (this.session.hasBottomTabBar()) {
      try {
        this.hdsTabsController.changeIndex(index);
      } catch (e) {
        // Ignore if HdsTabs is not mounted yet
      }
    }
    this.loadTabData(index);
  }

  private capsuleScopeSelectedIndex(): number {
    if (this.capsuleVM.scope === 'friends') {
      return 1;
    }
    if (this.capsuleVM.scope === 'self') {
      return 2;
    }
    return 0;
  }

  private capsuleScopeLabel(): string {
    if (this.capsuleVM.scope === 'friends') {
      return '好友';
    }
    if (this.capsuleVM.scope === 'self') {
      return '自己';
    }
    return '全站';
  }

  private selectCapsuleScopeByIndex(idx: number): void {
    let next: CapsuleScope = 'all';
    if (idx === 1) {
      next = 'friends';
    } else if (idx === 2) {
      next = 'self';
    }
    this.capsuleVM.selectScope(next);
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
      if (this.capsuleVM.scope === 'friends') {
        return '好友动态';
      }
      if (this.capsuleVM.scope === 'self') {
        return '我的动态';
      }
      return '公开最新 20 条';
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

  private buildTitleMenus(): HdsNavigationMenuContentOptions | undefined {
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
          }
        ]
      };
    }
    return undefined;
  }

  @Builder
  private buildTitleStackBuilder() {
    Row() {
      Blank()
      Select(this.capsuleScopeSelectOptions)
        .selected(this.capsuleScopeSelectedIndex())
        .value(this.capsuleScopeLabel())
        .controlSize(ControlSize.SMALL)
        .font({ size: 13, weight: FontWeight.Medium })
        .fontColor($r('app.color.text_primary'))
        .selectedOptionFont({ size: 14, weight: FontWeight.Medium })
        .selectedOptionFontColor(this.session.accentStrongColor())
        .selectedOptionBgColor(this.session.accentSoftColor())
        .optionFont({ size: 14, weight: FontWeight.Regular })
        .optionFontColor($r('app.color.text_primary'))
        .arrowPosition(ArrowPosition.END)
        .menuAlign(MenuAlignType.END, { dx: 0, dy: 8 })
        .systemMaterial(ImmersiveHelper.buildSelectButtonMaterial(this.session.settings.materialStyle))
        .menuSystemMaterial(ImmersiveHelper.buildSelectMenuMaterial(this.session.settings.materialStyle))
        .onSelect((idx: number) => {
          this.selectCapsuleScopeByIndex(idx);
        })
    }
    .width('100%')
    .height(56)
    .padding({ right: DesignTokens.pageMargin(this.session.contentBreakpoint) })
    .alignItems(VerticalAlign.Center)
    .hitTestBehavior(HitTestMode.Transparent)
  }

  private hasBottomFilterBar(): boolean {
    if (this.currentTabIndex === 1 || this.currentTabIndex === 3) {
      return true;
    }
    if (this.currentTabIndex === 2 && this.session.isLoggedIn && this.session.currentUser.username.length > 0) {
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
            labels: this.capsuleCategoryLabels,
            selectedIndex: this.capsuleVM.selectedCategoryIndex,
            inTitleBar: true,
            verticalPadding: 6,
            onSelectIndex: (idx: number) => {
              this.capsuleVM.selectCategoryByIndex(idx);
            }
          })
        } else if (this.currentTabIndex === 2 && this.session.isLoggedIn && this.session.currentUser.username.length > 0) {
          BgmNativeChipBar({
            labels: this.progressFilterLabels,
            selectedIndex: this.progressVM.selectedFilterIndex,
            inTitleBar: true,
            verticalPadding: 6,
            onSelectIndex: (idx: number) => {
              this.progressVM.selectFilterByIndex(idx);
            }
          })
        } else if (this.currentTabIndex === 3) {
          BgmNativeChipBar({
            labels: this.rakuenChannelLabels,
            selectedIndex: this.rakuenVM.selectedChannelIndex,
            inTitleBar: true,
            verticalPadding: 6,
            onSelectIndex: (idx: number) => {
              this.rakuenVM.selectChannelByIndex(idx);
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
        stackBuilder: this.currentTabIndex === 1
          ? (): void => this.buildTitleStackBuilder()
          : undefined,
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
    Row({ space: 10 }) {
      SymbolGlyph(this.currentTabIndex === index ? activeSymbol : normalSymbol)
        .fontSize(20)
        .fontColor([this.currentTabIndex === index ? this.session.accentStrongColor() : $r('app.color.text_secondary')])
      Text(title)
        .fontSize(14)
        .fontWeight(this.currentTabIndex === index ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(this.currentTabIndex === index ? this.session.accentStrongColor() : $r('app.color.text_secondary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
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
  }

  @Builder
  private buildSideRail() {
    Column() {
      Scroll() {
        Column({ space: 8 }) {
          Row({ space: 10 }) {
            BgmAppIcon({ iconSize: 34, iconRadius: 9 })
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
          .padding({ left: 8, right: 8, bottom: 10 })

          this.buildSideRailButton(0, '发现', $r('sys.symbol.compass_circle'), $r('sys.symbol.compass_circle_fill'))
          this.buildSideRailButton(1, '时间胶囊', $r('sys.symbol.worldclock'), $r('sys.symbol.worldclock_fill'))
          this.buildSideRailButton(2, '进度', $r('sys.symbol.square_grid_2x2'), $r('sys.symbol.checkmark_circle_fill'))
          this.buildSideRailButton(3, '超展开', $r('sys.symbol.message'), $r('sys.symbol.message_fill'))
          this.buildSideRailButton(4, '时光机', $r('sys.symbol.clock'), $r('sys.symbol.clock_fill'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .align(Alignment.Top)

      Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
        Row({ space: 6 }) {
          SymbolGlyph($r('sys.symbol.gearshape'))
            .fontSize(18)
            .fontColor([this.session.accentStrongColor()])
          Text('应用设置')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
        }
      }
      .width('100%')
      .height(42)
      .margin({ top: 10 })
      .onClick(() => {
        this.openSettings();
      })
    }
    .width(168 + this.session.leftAvoidWidth)
    .height('100%')
    .padding({
      top: Math.max(DesignTokens.SPACE_LG, this.session.topAvoidHeight + 12),
      bottom: Math.max(DesignTokens.SPACE_LG, this.session.bottomAvoidHeight + 12),
      left: 10 + this.session.leftAvoidWidth,
      right: 10
    })
    .backgroundColor(this.session.settings.materialStyle === 'off' ? $r('app.color.bg_surface') : Color.Transparent)
    .systemMaterial(this.buildSideRailMaterial())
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
          scrollers: this.capsuleScrollers,
          topContentOffset: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, true),
          onOpenTarget: (target: TimelineTargetItem, evt: TimelineEventItem, cardId: string) => {
            this.openCapsuleTarget(target, evt, cardId);
          },
          onOpenLogin: () => {
            this.openWebLogin();
          },
          onOpenSettings: () => {
            this.openSettings();
          }
        })
      }
      .tabBar(this.makeBottomTabStyle($r('sys.symbol.worldclock'), $r('sys.symbol.worldclock_fill'), '时间胶囊'))

      TabContent() {
        ProgressTabView({
          vm: this.progressVM,
          scrollers: this.progressScrollers,
          topContentOffset: ImmersiveHelper.titleBarTotalHeight(
            this.session.topAvoidHeight,
            this.session.isLoggedIn && this.session.currentUser.username.length > 0
          ),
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
          scrollers: this.rakuenScrollers,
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
          scrollers: this.timelineScrollers,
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
      this.session.saveLastTabIndex(index);
      this.resetTitleBarAndBars();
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
          scrollers: this.capsuleScrollers,
          topContentOffset: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, true),
          onOpenTarget: (target: TimelineTargetItem, evt: TimelineEventItem, cardId: string) => {
            this.openCapsuleTarget(target, evt, cardId);
          },
          onOpenLogin: () => {
            this.openWebLogin();
          },
          onOpenSettings: () => {
            this.openSettings();
          }
        })
      } else if (this.currentTabIndex === 2) {
        ProgressTabView({
          vm: this.progressVM,
          scrollers: this.progressScrollers,
          topContentOffset: ImmersiveHelper.titleBarTotalHeight(
            this.session.topAvoidHeight,
            this.session.isLoggedIn && this.session.currentUser.username.length > 0
          ),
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
          scrollers: this.rakuenScrollers,
          topContentOffset: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, true),
          onOpenTopic: (t: RakuenTopicItem) => {
            this.openTopicDetail(t);
          }
        })
      } else {
        TimelineTabView({
          vm: this.timelineVM,
          scrollers: this.timelineScrollers,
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
        if (this.showSideRail()) {
          this.buildSideRail()
          Divider()
            .vertical(true)
            .strokeWidth(0.5)
            .color($r('app.color.border_subtle'))
        }

        HdsNavigation(this.navStack) {
          if (!this.session.hasBottomTabBar()) {
            this.buildWideScreenTabBody()
          } else {
            this.buildPhoneFloatingTabs()
          }
        }
        .mode(NavigationMode.Stack)
        .titleMode(HdsNavigationTitleMode.MINI)
        .hideBackButton(true)
        .hideToolBar(true)
        .hideTitleBar(false, false)
        .titleBar(this.buildCurrentTitleBarOptions())
        .bindToScrollable(this.boundScrollers)
        .dynamicHideTitleBar({
          hideTitleArea: this.shouldEnableDynamicHide(),
          hideBottomBuilder: this.shouldEnableDynamicHide(),
          hideStatusBar: false,
          mode: HideMode.SCROLL_UP,
          hideOffset: 0,
          hideRatio: 1.0
        })
        .onNavBarStateChange((isVisible: boolean) => {
          this.updateNavStackDepth(isVisible ? 0 : Math.max(1, this.navStack.size()));
        })
        .withTheme({ enableThemeColorMode: true })
        .enabled(this.isNavInteractive)
        .onAreaChange((_oldArea: Area, newArea: Area) => {
          const originX: number = typeof newArea.globalPosition.x === 'number' ? newArea.globalPosition.x : 0;
          const originY: number = typeof newArea.globalPosition.y === 'number' ? newArea.globalPosition.y : 0;
          LongTakeTransitionManager.getInstance().updateHostOrigin(originX, originY);
          const contentW: number = typeof newArea.width === 'number' ? newArea.width : Number(newArea.width);
          if (!Number.isNaN(contentW) && contentW > 0) {
            this.session.syncContentWidth(contentW);
          }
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
