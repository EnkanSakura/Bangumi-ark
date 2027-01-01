import { HdsNavDestination, HdsNavDestinationTitleMode, HideMode } from '@kit.UIDesignKit';
import { ChannelMeta, CollectionTypeCode, FilterOption, RouteNames, SubjectTypeCode } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import {
  AnitabiPointItem,
  BlogDetailRouteParam,
  ChannelBlogItem,
  CharacterDetailRouteParam,
  CharacterItem,
  EpisodeDetailRouteParam,
  EpisodeItem,
  InfoboxRow,
  PersonDetailRouteParam,
  RatingBucket,
  RelatedSubjectItem,
  StaffItem,
  SubjectCommentItem,
  SubjectDetailRouteParam,
  SubjectTagItem,
  SubjectTopicItem,
  TagBrowserRouteParam,
  TopicDetailRouteParam
} from '../model/BangumiModels';
import { HtmlParser } from '../utils/HtmlParser';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { openRichLink } from '../utils/RichLinkNavigator';
import { RichContentParser, RichLinkTarget } from '../utils/RichContentParser';
import { TimeFormatHelper } from '../utils/TimeFormatHelper';
import { CardRectSnapshot, LongTakeTransform, LongTakeTransitionManager } from '../utils/LongTakeTransition';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { SubjectDetailViewModel } from '../viewmodel/SubjectDetailViewModel';
import {
  BgmEpisodeActionSheetContent,
  BgmEpisodeGridCell,
  BgmScoreBadge,
  BgmSectionLoading
} from '../views/components/CommonComponents';
import { BgmNetworkImage } from '../views/components/BgmNetworkImage';
import { ImageViewer, ImageViewerItem } from '../views/components/ImageViewer';
import {
  SubjectBlogSheetContent,
  SubjectTopicSheetContent
} from '../views/components/SubjectDetailSheets';

@Builder
export function SubjectDetailPageBuilder() {
  SubjectDetailPage()
}

@ComponentV2
struct FadeExpandToggle {
  @Param expanded: boolean = false;
  @Param reduceMotion: boolean = false;
  @Event onToggle: () => void = () => {};

  build() {
    Row() {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph($r('sys.symbol.chevron_down'))
          .fontSize(12)
          .fontColor([$r('app.color.text_tertiary')])
          .rotate({ angle: this.expanded ? 0 : 180 })
          .animation(this.reduceMotion ? undefined : { duration: 180, curve: Curve.EaseOut })
      }
      .width(56)
      .height(28)
      .borderRadius(DesignTokens.RADIUS_PILL)
    }
    .width('100%')
    .height(30)
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      this.onToggle();
    })
  }
}

@ComponentV2
struct RightSwipeHintWrap {
  @BuilderParam content: () => void = this.emptyContent;
  @Param fadeHeightFallback: number = 64;
  @Event onTrigger: () => void = () => {};
  @Local session: AppSessionStore = AppSessionStore.getInstance();
  @Local measuredHeight: number = 0;

  @Builder
  private emptyContent() {
  }

  private overlayHeight(): number {
    return this.measuredHeight > 0 ? this.measuredHeight : this.fadeHeightFallback;
  }

  private fadeBaseHex(): string {
    return this.session.isEffectiveDarkMode() ? '1D1E20' : 'F7F6F7';
  }

  private fadeTransparentColor(): string {
    return `#00${this.fadeBaseHex()}`;
  }

  private fadeMidColor(): string {
    const mode: string = this.session.settings.materialStyle;
    if (mode === 'ultra_thin') {
      return `#40${this.fadeBaseHex()}`;
    }
    if (mode === 'regular') {
      return `#78${this.fadeBaseHex()}`;
    }
    return `#5A${this.fadeBaseHex()}`;
  }

  private fadeEndColor(): string {
    const mode: string = this.session.settings.materialStyle;
    if (mode === 'ultra_thin') {
      return `#C7${this.fadeBaseHex()}`;
    }
    if (mode === 'regular') {
      return `#F0${this.fadeBaseHex()}`;
    }
    if (mode === 'off') {
      return `#EC${this.fadeBaseHex()}`;
    }
    return `#DB${this.fadeBaseHex()}`;
  }

  private blurRadii(): number[] {
    const mode: string = this.session.settings.materialStyle;
    if (mode === 'ultra_thin') {
      return [2, 5, 9];
    }
    if (mode === 'regular') {
      return [4, 10, 18];
    }
    return [3, 7, 13];
  }

  build() {
    Stack({ alignContent: Alignment.End }) {
      Column() {
        this.content()
      }
      .width('100%')
      .onAreaChange((_oldArea: Area, newArea: Area) => {
        if (typeof newArea.height === 'number' && newArea.height > 0 && Math.abs(newArea.height - this.measuredHeight) > 1) {
          this.measuredHeight = newArea.height;
        }
      })

      if (this.session.settings.showSubjectSwipeHint) {
        Stack({ alignContent: Alignment.End }) {
          if (this.session.settings.materialStyle !== 'off') {
            Row()
              .width(48)
              .height(this.overlayHeight())
              .backdropBlur(this.blurRadii()[0])
              .hitTestBehavior(HitTestMode.None)

            Row()
              .width(32)
              .height(this.overlayHeight())
              .backdropBlur(this.blurRadii()[1])
              .hitTestBehavior(HitTestMode.None)

            Row()
              .width(18)
              .height(this.overlayHeight())
              .backdropBlur(this.blurRadii()[2])
              .hitTestBehavior(HitTestMode.None)
          }

          Row()
            .width(48)
            .height(this.overlayHeight())
            .hitTestBehavior(HitTestMode.None)
            .linearGradient({
              angle: 90,
              colors: [
                [this.fadeTransparentColor(), 0.0],
                [this.fadeMidColor(), 0.55],
                [this.fadeEndColor(), 1.0]
              ]
            })

          Stack({ alignContent: Alignment.Center }) {
            SymbolGlyph($r('sys.symbol.chevron_left'))
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor([$r('app.color.text_secondary')])
          }
          .width(36)
          .height(44)
          .margin({ right: 4 })
          .onClick(() => {
            this.onTrigger();
          })
        }
        .width(48)
        .height(this.overlayHeight())
        .hitTestBehavior(HitTestMode.Transparent)
      }
    }
    .width('100%')
  }
}

@ComponentV2
struct SubjectDetailPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  private leftScroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();
  private vm: SubjectDetailViewModel = new SubjectDetailViewModel();

  @Local showCollectSheet: boolean = false;
  @Local showEpisodeSheet: boolean = false;
  @Local showSectionDetailSheet: boolean = false;
  @Local activeDetailSheetKey: string = '';
  @Local showReaderSheet: boolean = false;
  @Local showHdViewer: boolean = false;

  @Builder
  private buildHdViewerModal() {
    ImageViewer({
      images: [this.buildCoverViewerItem()],
      initialIndex: 0,
      onClose: () => {
        this.showHdViewer = false;
      }
    })
  }

  private buildCoverViewerItem(): ImageViewerItem {
    const item: ImageViewerItem = {
      previewUrl: this.vm.subject.coverUrl,
      originalUrl: this.vm.subject.coverLargeUrl.length > 0
        ? this.vm.subject.coverLargeUrl
        : HtmlParser.toLargeImageUrl(this.vm.subject.coverUrl),
      title: this.vm.subject.displayTitle(this.session.settings.titleLanguage)
    };
    return item;
  }
  @Local readerKind: string = '';
  @Local readerBlog: ChannelBlogItem = new ChannelBlogItem();
  @Local readerTopic: SubjectTopicItem = new SubjectTopicItem();

  @Local draftCollectionType: number = CollectionTypeCode.DOING;
  @Local draftRate: number = 8;
  @Local draftComment: string = '';
  @Local commentFilterKey: string = 'all';
  @Local selectedEpisode: EpisodeItem | null = null;
  @Local menuEpisode: EpisodeItem = new EpisodeItem();

  @Local transitionScaleX: number = 1;
  @Local transitionScaleY: number = 1;
  @Local transitionTx: number = 0;
  @Local transitionTy: number = 0;
  @Local transitionRadius: number = 0;
  @Local transitionOpacity: number = 1;
  @Local isLongTakeActive: boolean = false;
  private navDestId: string = '';
  private hostWidthVp: number = 390;
  private hostHeightVp: number = 844;
  private lastSubjectId: number = 0;
  private lastTitleHint: string = '';
  private lastCoverHint: string = '';

  private readonly collectionStatusChoices: FilterOption[] = [
    new FilterOption('wish', '想看', CollectionTypeCode.WISH),
    new FilterOption('doing', '在看', CollectionTypeCode.DOING),
    new FilterOption('collect', '看过', CollectionTypeCode.COLLECT),
    new FilterOption('on_hold', '搁置', CollectionTypeCode.ON_HOLD),
    new FilterOption('dropped', '抛弃', CollectionTypeCode.DROPPED)
  ];

  private readonly commentFilterChoices: FilterOption[] = [
    new FilterOption('all', '全部', 0),
    new FilterOption('good', '好评 8+', 1),
    new FilterOption('mid', '中评 5-7', 2),
    new FilterOption('low', '差评 ≤4', 3)
  ];

  private readonly rateChoices: number[] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];

  aboutToDisappear(): void {
    LongTakeTransitionManager.getInstance().unregisterTarget(this.navDestId);
  }

  private pageMargin(): number {
    return DesignTokens.pageMargin(this.session.contentBreakpoint);
  }

  private primaryPaneMargin(): number {
    return this.session.isSubjectDualPane() ? DesignTokens.SPACE_LG : this.pageMargin();
  }

  private sectionMargin(isPrimaryPane: boolean): number {
    return isPrimaryPane ? this.primaryPaneMargin() : this.pageMargin();
  }

  private isOverlaySideSheet(): boolean {
    return this.session.sheetPreferType(true) === SheetType.SIDE;
  }

  private buildOverlaySheetOptions(sheetTitle: string, onSheetDisappear: () => void): SheetOptions {
    const sheetType: SheetType = this.session.sheetPreferType(true);
    const isSide: boolean = sheetType === SheetType.SIDE;
    const opts: SheetOptions = {
      preferType: sheetType,
      radius: ImmersiveHelper.buildSheetRadius(),
      dragBar: !isSide,
      showClose: !isSide,
      showInSubWindow: false,
      systemMaterial: ImmersiveHelper.buildSheetMaterial(this.session.settings.materialStyle),
      onDisappear: onSheetDisappear
    };
    if (isSide) {
      opts.width = 440;
    } else {
      opts.title = { title: sheetTitle };
      opts.detents = this.session.sheetDetentOrder();
    }
    return opts;
  }

  private topBarHeight(): number {
    return ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, false);
  }

  private fadeTransparentColor(): string {
    return this.session.isEffectiveDarkMode() ? '#001D1E20' : '#00F7F6F7';
  }

  private fadeOpaqueColor(): string {
    return this.session.isEffectiveDarkMode() ? '#FF1D1E20' : '#FFF7F6F7';
  }

  private runLongTakeEnter(rect: CardRectSnapshot, onComplete: () => void): void {
    const mgr: LongTakeTransitionManager = LongTakeTransitionManager.getInstance();
    const initial: LongTakeTransform = LongTakeTransitionManager.computeInitialTransform(
      rect,
      this.hostWidthVp,
      this.hostHeightVp,
      mgr.getHostOriginX(),
      mgr.getHostOriginY()
    );
    this.isLongTakeActive = true;
    this.transitionScaleX = initial.scaleX;
    this.transitionScaleY = initial.scaleY;
    this.transitionTx = initial.translateX;
    this.transitionTy = initial.translateY;
    this.transitionRadius = initial.radiusVp;
    this.transitionOpacity = 0.88;
    try {
      this.getUIContext().animateTo({
        curve: LongTakeTransitionManager.createSpringCurve(false),
        onFinish: () => {
          this.isLongTakeActive = false;
          this.transitionRadius = 0;
          onComplete();
        }
      }, () => {
        this.transitionScaleX = 1;
        this.transitionScaleY = 1;
        this.transitionTx = 0;
        this.transitionTy = 0;
        this.transitionRadius = 0;
        this.transitionOpacity = 1;
      });
    } catch (e) {
      this.transitionScaleX = 1;
      this.transitionScaleY = 1;
      this.transitionTx = 0;
      this.transitionTy = 0;
      this.transitionRadius = 0;
      this.transitionOpacity = 1;
      this.isLongTakeActive = false;
      onComplete();
    }
  }

  private runLongTakeExit(rect: CardRectSnapshot, onComplete: () => void): void {
    const mgr: LongTakeTransitionManager = LongTakeTransitionManager.getInstance();
    const target: LongTakeTransform = LongTakeTransitionManager.computeInitialTransform(
      rect,
      this.hostWidthVp,
      this.hostHeightVp,
      mgr.getHostOriginX(),
      mgr.getHostOriginY()
    );
    this.isLongTakeActive = true;
    try {
      this.getUIContext().animateTo({
        curve: LongTakeTransitionManager.createSpringCurve(true),
        onFinish: () => {
          this.isLongTakeActive = false;
          onComplete();
        }
      }, () => {
        this.transitionScaleX = target.scaleX;
        this.transitionScaleY = target.scaleY;
        this.transitionTx = target.translateX;
        this.transitionTy = target.translateY;
        this.transitionRadius = target.radiusVp;
        this.transitionOpacity = 0.12;
      });
    } catch (e) {
      this.isLongTakeActive = false;
      onComplete();
    }
  }

  private showToast(msg: string): void {
    if (msg.length === 0) {
      return;
    }
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 1800 });
    } catch (e) {
      // Ignore toast failure
    }
  }

  private openCollectionEditor(): void {
    this.draftCollectionType = this.vm.userCollectionType > 0 ? this.vm.userCollectionType : CollectionTypeCode.DOING;
    this.draftRate = this.vm.userRate > 0 ? this.vm.userRate : 8;
    this.draftComment = this.vm.userComment;
    if (this.showCollectSheet) {
      this.showCollectSheet = false;
      setTimeout(() => {
        this.showCollectSheet = true;
      }, 60);
      return;
    }
    this.showCollectSheet = true;
  }

  private openSectionDetailSheet(sheetKey: string): void {
    this.activeDetailSheetKey = sheetKey;
    if (sheetKey === 'comments') {
      this.commentFilterKey = 'all';
    } else if (sheetKey === 'blogs') {
      this.vm.openReviewsSheet(false);
    } else if (sheetKey === 'topics') {
      this.vm.openTopicsSheet(false);
    }
    if (this.showSectionDetailSheet) {
      return;
    }
    this.showSectionDetailSheet = true;
  }

  private openDirectBlogSheet(blog: ChannelBlogItem, fromSectionSheet: boolean = false): void {
    if (blog.id.length === 0) {
      return;
    }
    if (this.session.settings.subjectPostOpenMode === 'page') {
      if (fromSectionSheet) {
        this.showSectionDetailSheet = false;
      }
      const param: BlogDetailRouteParam = {
        blogId: blog.id,
        titleHint: blog.title,
        authorHint: blog.authorName,
        subjectIdHint: this.vm.subject.id,
        subjectTitleHint: this.vm.subject.displayTitle(this.session.settings.titleLanguage),
        webUrl: blog.webUrl
      };
      this.navPathStack.pushPathByName(RouteNames.BLOG_DETAIL, param);
      return;
    }
    this.readerKind = 'blog';
    this.readerBlog = blog;
    this.showReaderSheet = true;
  }

  private openDirectTopicSheet(topic: SubjectTopicItem, fromSectionSheet: boolean = false): void {
    if (topic.topicId.length === 0) {
      return;
    }
    if (this.session.settings.subjectPostOpenMode === 'page') {
      if (fromSectionSheet) {
        this.showSectionDetailSheet = false;
      }
      const param: TopicDetailRouteParam = {
        topicId: topic.topicId,
        topicType: 'subject',
        titleHint: topic.title,
        sourceHint: this.vm.subject.displayTitle(this.session.settings.titleLanguage),
        webUrl: topic.webUrl
      };
      this.navPathStack.pushPathByName(RouteNames.TOPIC_DETAIL, param);
      return;
    }
    this.readerKind = 'topic';
    this.readerTopic = topic;
    this.showReaderSheet = true;
  }

  private openEpisodeActionMenu(ep: EpisodeItem): void {
    this.selectedEpisode = ep;
    this.menuEpisode = ep;
    this.showEpisodeSheet = true;
  }

  private openDefaultEpisodeDetail(): void {
    if (this.vm.episodes.length === 0) {
      this.showToast('章节列表暂未加载完成');
      return;
    }
    if (this.selectedEpisode !== null) {
      this.pushEpisodeDiscussion(this.selectedEpisode);
      return;
    }
    for (let i: number = 0; i < this.vm.episodes.length; i++) {
      if (this.vm.episodes[i].userStatus === 0) {
        this.pushEpisodeDiscussion(this.vm.episodes[i]);
        return;
      }
    }
    this.pushEpisodeDiscussion(this.vm.episodes[0]);
  }

  private pushRelatedSubject(rel: RelatedSubjectItem): void {
    const param: SubjectDetailRouteParam = {
      subjectId: rel.id,
      titleHint: rel.displayTitle(this.session.settings.titleLanguage),
      coverHint: rel.coverUrl
    };
    this.navPathStack.pushPathByName(RouteNames.SUBJECT_DETAIL, param);
  }

  private pushEpisodeDiscussion(ep: EpisodeItem): void {
    if (ep.id <= 0) {
      return;
    }
    const param: EpisodeDetailRouteParam = {
      episodeId: ep.id,
      subjectId: this.vm.subject.id,
      subjectTitle: this.vm.subject.displayTitle(this.session.settings.titleLanguage),
      epNumberText: ep.displayNumber(),
      epTitleHint: ep.displayTitle(this.session.settings.titleLanguage)
    };
    this.navPathStack.pushPathByName(RouteNames.EPISODE_DETAIL, param);
  }

  private pushCharacterDetail(ch: CharacterItem): void {
    if (ch.id <= 0) {
      return;
    }
    const param: CharacterDetailRouteParam = {
      characterId: ch.id,
      nameHint: ch.name,
      avatarHint: ch.avatarUrl
    };
    this.navPathStack.pushPathByName(RouteNames.CHARACTER_DETAIL, param);
  }

  private pushPersonDetail(st: StaffItem): void {
    if (st.id <= 0) {
      return;
    }
    const param: PersonDetailRouteParam = {
      personId: st.id,
      nameHint: st.name,
      avatarHint: st.avatarUrl
    };
    this.navPathStack.pushPathByName(RouteNames.PERSON_DETAIL, param);
  }

  private pushTagBrowser(tagName: string): void {
    const param: TagBrowserRouteParam = {
      channelSlug: ChannelMeta.typeCodeToSlug(this.vm.subject.subjectType),
      initialTag: tagName
    };
    this.navPathStack.pushPathByName(RouteNames.TAG_BROWSER, param);
  }

  private openExternalUrl(url: string): void {
    const target: string = url.trim().length > 0
      ? url.trim()
      : `https://www.anitabi.cn/map?bangumiId=${this.vm.subject.id}`;
    const ok: boolean = this.session.openExternalUrl(target);
    if (!ok) {
      this.showToast(`无法拉起浏览器，请访问 ${target}`);
    }
  }

  private handleTapEpisode(ep: EpisodeItem): void {
    this.selectedEpisode = ep;
    const action: string = this.session.settings.episodeTapAction;
    if (action === 'sheet') {
      this.openEpisodeActionMenu(ep);
      return;
    }
    if (action === 'preview') {
      this.pushEpisodeDiscussion(ep);
      return;
    }
    this.vm.toggleEpisodeWatched(ep).then((msg: string) => {
      this.showToast(msg);
    });
  }

  private filteredComments(): SubjectCommentItem[] {
    if (this.commentFilterKey === 'all') {
      return this.vm.comments;
    }
    const out: SubjectCommentItem[] = [];
    for (let i: number = 0; i < this.vm.comments.length; i++) {
      const c: SubjectCommentItem = this.vm.comments[i];
      if (this.commentFilterKey === 'good' && c.rating >= 8) {
        out.push(c);
      } else if (this.commentFilterKey === 'mid' && c.rating >= 5 && c.rating <= 7) {
        out.push(c);
      } else if (this.commentFilterKey === 'low' && c.rating > 0 && c.rating <= 4) {
        out.push(c);
      }
    }
    return out;
  }

  private detailSheetTitle(): string {
    if (this.activeDetailSheetKey === 'summary') {
      return '条目完整信息';
    }
    if (this.activeDetailSheetKey === 'blogs') {
      return '日志';
    }
    if (this.activeDetailSheetKey === 'topics') {
      return '帖子';
    }
    if (this.activeDetailSheetKey === 'comments') {
      return '吐槽';
    }
    return '详情';
  }

  private showLandmarksSection(): boolean {
    if (this.vm.anitabi.points.length > 0) {
      return true;
    }
    return this.vm.subject.subjectType === SubjectTypeCode.ANIME || this.vm.subject.subjectType === SubjectTypeCode.REAL;
  }

  private collectionPrimaryLabel(): string {
    if (this.session.isLoggedIn) {
      if (this.vm.userCollectionType > 0) {
        const verb: string = SubjectTypeCode.actionVerb(this.vm.subject.subjectType, this.vm.userCollectionType);
        const ratePart: string = this.vm.userRate > 0 ? ` · ${this.vm.userRate} 分` : '';
        return `已标记「${verb}」${ratePart}`;
      }
      return '收藏条目';
    }
    return this.vm.isLocallyTracked ? '已加入追番 · 管理收藏' : '收藏 / 加入追番';
  }

  private retryAll(): void {
    if (this.lastSubjectId > 0) {
      this.vm.load(this.lastSubjectId, this.lastTitleHint, this.lastCoverHint);
    }
  }

  // ==================== Shared Helpers ====================

  @Builder
  private buildSectionDivider(isPrimaryPane: boolean = false) {
    Divider()
      .strokeWidth(0.5)
      .color($r('app.color.border_subtle'))
      .margin({ left: this.sectionMargin(isPrimaryPane), right: this.sectionMargin(isPrimaryPane) })
  }

  @Builder
  private buildSectionHeader(title: string, subtitle: string, isPrimaryPane: boolean = false) {
    Row({ space: DesignTokens.SPACE_SM }) {
      Text(title)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      if (subtitle.length > 0) {
        Text(subtitle)
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
      } else {
        Blank()
      }
    }
    .width('100%')
    .padding({ left: this.sectionMargin(isPrimaryPane), right: this.sectionMargin(isPrimaryPane) })
    .alignItems(VerticalAlign.Bottom)
  }

  @Builder
  private buildFadeOverlay() {
    Column()
      .width('100%')
      .height(48)
      .hitTestBehavior(HitTestMode.None)
      .linearGradient({
        angle: 180,
        colors: [
          [this.fadeTransparentColor(), 0.0],
          [this.fadeOpaqueColor(), 1.0]
        ]
      })
  }

  @Builder
  private buildInlineError(message: string, isPrimaryPane: boolean = false) {
    Row({ space: DesignTokens.SPACE_SM }) {
      Text(message.length > 0 ? message : '加载失败，点击重试')
        .fontSize(12)
        .fontColor($r('app.color.text_tertiary'))
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text('重试')
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.session.accentStrongColor())
        .onClick(() => {
          this.retryAll();
        })
    }
    .width('100%')
    .padding({
      left: this.sectionMargin(isPrimaryPane),
      right: this.sectionMargin(isPrimaryPane),
      top: DesignTokens.SPACE_SM,
      bottom: DesignTokens.SPACE_SM
    })
  }

  // ==================== Sheets ====================

  @Builder
  private buildCollectionSheet() {
    Column() {
      Row() {
        Text(this.session.isLoggedIn ? '收藏与评价' : '收藏与本地追番')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Blank()
        Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
          SymbolGlyph($r('sys.symbol.xmark'))
            .fontSize(16)
            .fontColor([$r('app.color.text_secondary')])
        }
        .width(34)
        .height(34)
        .onClick(() => {
          this.showCollectSheet = false;
        })
      }
      .width('100%')
      .padding({
        left: DesignTokens.SPACE_XL,
        right: DesignTokens.SPACE_XL,
        top: DesignTokens.SPACE_LG,
        bottom: DesignTokens.SPACE_MD
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      Scroll() {
        Column({ space: DesignTokens.SPACE_LG }) {
          Column({ space: DesignTokens.SPACE_SM }) {
            Text('收藏状态')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))

            Row({ space: DesignTokens.SPACE_SM_XS }) {
              ForEach(this.collectionStatusChoices, (opt: FilterOption) => {
                Button(SubjectTypeCode.actionVerb(this.vm.subject.subjectType, opt.code), {
                  type: ButtonType.Capsule,
                  buttonStyle: this.draftCollectionType === opt.code
                    ? ButtonStyleMode.EMPHASIZED
                    : ButtonStyleMode.NORMAL
                })
                  .layoutWeight(1)
                  .height(38)
                  .fontSize(12)
                  .fontWeight(this.draftCollectionType === opt.code ? FontWeight.Bold : FontWeight.Medium)
                  .fontColor(this.draftCollectionType === opt.code ? Color.White : $r('app.color.text_secondary'))
                  .backgroundColor(this.draftCollectionType === opt.code
                    ? this.session.accentColor()
                    : $r('app.color.bg_surface_muted'))
                  .padding({ left: 4, right: 4 })
                  .onClick(() => {
                    this.draftCollectionType = opt.code;
                  })
              }, (opt: FilterOption) => `col_opt_${opt.code}_${this.draftCollectionType}`)
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          if (this.session.isLoggedIn) {
            Column({ space: DesignTokens.SPACE_SM }) {
              Row() {
                Text('我的评分')
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_secondary'))
                Blank()
                Text(this.draftRate > 0 ? `${this.draftRate} 分` : '暂不评分')
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.bgm_star'))
              }
              .width('100%')

              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(this.rateChoices, (scoreVal: number) => {
                  Button(`${scoreVal}`, { type: ButtonType.Normal, stateEffect: true })
                    .fontSize(13)
                    .fontWeight(this.draftRate === scoreVal ? FontWeight.Bold : FontWeight.Regular)
                    .fontColor(this.draftRate === scoreVal ? Color.White : $r('app.color.text_secondary'))
                    .backgroundColor(this.draftRate === scoreVal ? $r('app.color.bgm_star') : $r('app.color.bg_surface_muted'))
                    .width(34)
                    .height(32)
                    .padding(0)
                    .borderRadius(DesignTokens.RADIUS_XS)
                    .margin({ right: DesignTokens.SPACE_SM_XS, bottom: DesignTokens.SPACE_SM_XS })
                    .onClick(() => {
                      this.draftRate = this.draftRate === scoreVal ? 0 : scoreVal;
                    })
                }, (scoreVal: number) => `rate_${scoreVal}_${this.draftRate}`)
              }
              .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)

            TextArea({ placeholder: '写下你的简评或吐槽（最多 200 字）…', text: this.draftComment })
              .width('100%')
              .height(92)
              .fontSize(14)
              .fontColor($r('app.color.text_primary'))
              .placeholderColor($r('app.color.text_tertiary'))
              .backgroundColor($r('app.color.bg_surface_muted'))
              .borderRadius(DesignTokens.RADIUS_SM)
              .onChange((val: string) => {
                this.draftComment = val;
              })

            Button(this.vm.isSavingCollection ? '正在同步…' : '保存并同步到 Bangumi', {
              type: ButtonType.Capsule,
              buttonStyle: ButtonStyleMode.EMPHASIZED
            })
              .width('100%')
              .height(44)
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .backgroundColor(this.session.accentColor())
              .enabled(!this.vm.isSavingCollection)
              .onClick(() => {
                this.vm.saveCloudCollection(this.draftCollectionType, this.draftRate, this.draftComment).then((msg: string) => {
                  this.showToast(msg);
                  this.showCollectSheet = false;
                });
              })
          } else {
            Text('当前未绑定 Bangumi Access Token，选择状态后将保存到本地追番格子；绑定 Token 后可同步收藏状态、评分与短评到云端。')
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .lineHeight(19)
              .width('100%')

            Button(this.vm.isLocallyTracked ? '更新本地追番' : '加入本地追番格子', {
              type: ButtonType.Capsule,
              buttonStyle: ButtonStyleMode.EMPHASIZED
            })
              .width('100%')
              .height(44)
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .backgroundColor(this.session.accentColor())
              .onClick(() => {
                ImmersiveHelper.triggerLightHaptic(this.session.settings.enableGridHaptic);
                this.vm.saveLocalTrack().then((msg: string) => {
                  this.showToast(msg);
                  this.showCollectSheet = false;
                });
              })

            Row({ space: DesignTokens.SPACE_SM }) {
              if (this.vm.isLocallyTracked) {
                Button('移出本地追番', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                  .layoutWeight(1)
                  .height(40)
                  .fontSize(13)
                  .fontColor($r('app.color.text_secondary'))
                  .backgroundColor($r('app.color.bg_surface_muted'))
                  .onClick(() => {
                    this.vm.toggleLocalTrack().then((msg: string) => {
                      this.showToast(msg);
                      this.showCollectSheet = false;
                    });
                  })
              }

              Button('去绑定 Token 同步云端', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                .layoutWeight(1)
                .height(40)
                .fontSize(13)
                .fontColor(this.session.accentStrongColor())
                .backgroundColor(this.session.accentSoftColor())
                .onClick(() => {
                  this.showCollectSheet = false;
                  this.navPathStack.pushPathByName(RouteNames.SETTINGS, null);
                })
            }
            .width('100%')
          }
        }
        .width('100%')
        .padding({
          left: DesignTokens.SPACE_XL,
          right: DesignTokens.SPACE_XL,
          top: DesignTokens.SPACE_LG,
          bottom: Math.max(DesignTokens.PAGE_MARGIN_BOTTOM, this.session.bottomAvoidHeight + DesignTokens.SPACE_MD)
        })
      }
      .width('100%')
      .layoutWeight(1)
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private buildEpisodeSheet() {
    BgmEpisodeActionSheetContent({
      episode: this.menuEpisode,
      subjectTitle: this.vm.subject.displayTitle(this.session.settings.titleLanguage),
      showDiscussionAction: true,
      onSelectStatus: (statusCode: number) => {
        const epRef: EpisodeItem = this.menuEpisode;
        this.showEpisodeSheet = false;
        this.vm.setEpisodeStatus(epRef, statusCode).then((msg: string) => {
          this.showToast(msg);
        });
      },
      onWatchUpTo: () => {
        const epRef: EpisodeItem = this.menuEpisode;
        this.showEpisodeSheet = false;
        this.vm.watchUpToEpisode(epRef).then((msg: string) => {
          this.showToast(msg);
        });
      },
      onOpenDiscussion: () => {
        const epRef: EpisodeItem = this.menuEpisode;
        this.showEpisodeSheet = false;
        this.pushEpisodeDiscussion(epRef);
      },
      onClose: () => {
        this.showEpisodeSheet = false;
      }
    })
  }

  @Builder
  private buildSheetInlineStatus(message: string) {
    Row({ space: DesignTokens.SPACE_SM }) {
      LoadingProgress()
        .width(16)
        .height(16)
        .color(this.session.accentColor())
      Text(message)
        .fontSize(12)
        .fontColor($r('app.color.text_tertiary'))
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
    .padding({
      left: DesignTokens.SPACE_XL,
      right: DesignTokens.SPACE_XL,
      top: DesignTokens.SPACE_MD,
      bottom: DesignTokens.SPACE_MD
    })
  }

  @Builder
  private buildSheetRetryBanner(message: string, retryKind: string) {
    Row({ space: DesignTokens.SPACE_SM }) {
      Text(message)
        .fontSize(12)
        .fontColor($r('app.color.text_tertiary'))
        .layoutWeight(1)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text('重试')
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.session.accentStrongColor())
        .onClick(() => {
          if (retryKind === 'reviews_more') {
            this.vm.retryReviews();
          } else if (retryKind === 'topics') {
            this.vm.openTopicsSheet(true);
          } else {
            this.vm.openReviewsSheet(true);
          }
        })
    }
    .width('100%')
    .padding({
      left: DesignTokens.SPACE_XL,
      right: DesignTokens.SPACE_XL,
      top: DesignTokens.SPACE_MD,
      bottom: DesignTokens.SPACE_MD
    })
  }

  @Builder
  private buildSideSheetHeader(isReader: boolean) {
    Column() {
      Row({ space: DesignTokens.SPACE_MD }) {
        Text(isReader ? (this.readerKind === 'blog' ? '日志详情' : '帖子详情') : this.detailSheetTitle())
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)

        Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
          SymbolGlyph($r('sys.symbol.xmark'))
            .fontSize(16)
            .fontColor([$r('app.color.text_secondary')])
        }
        .width(36)
        .height(36)
        .onClick(() => {
          if (isReader) {
            this.showReaderSheet = false;
          } else {
            this.showSectionDetailSheet = false;
          }
        })
      }
      .width('100%')
      .padding({
        left: DesignTokens.SPACE_XL,
        right: DesignTokens.SPACE_XL + this.session.rightAvoidWidth,
        top: Math.max(this.session.topAvoidHeight, 24) + 12,
        bottom: DesignTokens.SPACE_MD
      })
      .alignItems(VerticalAlign.Center)

      Divider()
        .strokeWidth(0.5)
        .color($r('app.color.border_subtle'))
    }
    .width('100%')
  }

  @Builder
  private buildReaderSheet() {
    Column() {
      if (this.isOverlaySideSheet()) {
        this.buildSideSheetHeader(true)
      }

      Column() {
        if (this.readerKind === 'blog') {
          SubjectBlogSheetContent({
            blogId: this.readerBlog.id,
            titleHint: this.readerBlog.title,
            authorHint: this.readerBlog.authorName,
            onOpenLink: (url: string) => {
              const target: RichLinkTarget = RichContentParser.classifyLink(url, this.session.settings.webBaseUrl());
              if (target.kind !== 'external' && target.kind !== 'none') {
                this.showReaderSheet = false;
              }
              openRichLink(url, this.navPathStack, this.session);
            }
          })
        } else {
          SubjectTopicSheetContent({
            topicId: this.readerTopic.topicId,
            topicType: 'subject',
            titleHint: this.readerTopic.title,
            sourceHint: this.vm.subject.displayTitle(this.session.settings.titleLanguage),
            webUrl: this.readerTopic.webUrl,
            onOpenLink: (url: string) => {
              const target: RichLinkTarget = RichContentParser.classifyLink(url, this.session.settings.webBaseUrl());
              if (target.kind !== 'external' && target.kind !== 'none') {
                this.showReaderSheet = false;
              }
              openRichLink(url, this.navPathStack, this.session);
            }
          })
        }
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private buildSectionDetailSheet() {
    Column() {
      if (this.isOverlaySideSheet()) {
        this.buildSideSheetHeader(false)
      }

      if (this.activeDetailSheetKey === 'blogs') {
      List({ space: 0 }) {
        if (this.vm.isLoadingReviews && this.vm.allReviews.length === 0) {
          ListItem() {
            BgmSectionLoading({ message: '加载完整日志…', minHeight: 160 })
          }
        } else if (this.vm.allReviews.length === 0) {
          ListItem() {
            if (this.vm.reviewsError.length > 0) {
              this.buildSheetRetryBanner(this.vm.reviewsError, 'reviews')
            } else {
              Text('暂无日志')
                .fontSize(13)
                .fontColor($r('app.color.text_tertiary'))
                .width('100%')
                .textAlign(TextAlign.Center)
                .padding({ top: 48, bottom: 48 })
            }
          }
        } else {
          if (this.vm.isLoadingReviews) {
            ListItem() {
              this.buildSheetInlineStatus('正在同步完整日志…')
            }
          } else if (this.vm.reviewsError.length > 0 && this.vm.reviewsPage <= 0) {
            ListItem() {
              this.buildSheetRetryBanner(this.vm.reviewsError, 'reviews')
            }
          }

          ForEach(this.vm.allReviews, (blog: ChannelBlogItem, idx: number) => {
            ListItem() {
              Column() {
                this.buildBlogRow(blog, 4, true)
                if (idx < this.vm.allReviews.length - 1) {
                  Divider()
                    .strokeWidth(0.5)
                    .color($r('app.color.border_subtle'))
                    .margin({ left: DesignTokens.SPACE_XL, right: DesignTokens.SPACE_XL })
                }
              }
              .width('100%')
            }
          }, (blog: ChannelBlogItem, idx: number) => blog.id.length > 0 ? `sbs_${blog.id}` : `sbs_idx_${idx}`)

          if (this.vm.isLoadingMoreReviews) {
            ListItem() {
              this.buildSheetInlineStatus('正在加载更多日志…')
            }
          } else if (this.vm.reviewsError.length > 0 && this.vm.reviewsPage > 0) {
            ListItem() {
              this.buildSheetRetryBanner(this.vm.reviewsError, 'reviews_more')
            }
          } else if (this.vm.reviewsHasMore) {
            ListItem() {
              Text('上拉或点击加载更多日志')
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
                .width('100%')
                .textAlign(TextAlign.Center)
                .padding({ top: DesignTokens.SPACE_MD, bottom: DesignTokens.SPACE_MD })
                .onClick(() => {
                  this.vm.loadMoreReviews();
                })
            }
          } else if (!this.vm.isLoadingReviews && this.vm.reviewsPage > 0) {
            ListItem() {
              Text(`已显示全部 ${this.vm.allReviews.length} 篇日志`)
                .fontSize(11)
                .fontColor($r('app.color.text_tertiary'))
                .width('100%')
                .textAlign(TextAlign.Center)
                .padding({ top: DesignTokens.SPACE_MD, bottom: DesignTokens.SPACE_MD })
            }
          }
        }
      }
      .width('100%')
      .layoutWeight(1)
      .cachedCount(6, true)
      .contentEndOffset(DesignTokens.PAGE_MARGIN_BOTTOM + 12)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .onReachEnd(() => {
        if (
          this.vm.allReviews.length > 0 &&
          this.vm.reviewsHasMore &&
          !this.vm.isLoadingReviews &&
          !this.vm.isLoadingMoreReviews &&
          this.vm.reviewsError.length === 0
        ) {
          this.vm.loadMoreReviews();
        }
      })
    } else if (this.activeDetailSheetKey === 'topics') {
      List({ space: 0 }) {
        if (this.vm.isLoadingTopics && this.vm.allTopics.length === 0) {
          ListItem() {
            BgmSectionLoading({ message: '加载完整帖子…', minHeight: 160 })
          }
        } else if (this.vm.allTopics.length === 0) {
          ListItem() {
            if (this.vm.topicsError.length > 0) {
              this.buildSheetRetryBanner(this.vm.topicsError, 'topics')
            } else {
              Text('暂无讨论帖子')
                .fontSize(13)
                .fontColor($r('app.color.text_tertiary'))
                .width('100%')
                .textAlign(TextAlign.Center)
                .padding({ top: 48, bottom: 48 })
            }
          }
        } else {
          if (this.vm.isLoadingTopics) {
            ListItem() {
              this.buildSheetInlineStatus('正在同步完整帖子…')
            }
          } else if (this.vm.topicsError.length > 0) {
            ListItem() {
              this.buildSheetRetryBanner(this.vm.topicsError, 'topics')
            }
          }

          ForEach(this.vm.allTopics, (topic: SubjectTopicItem, idx: number) => {
            ListItem() {
              Column() {
                this.buildTopicRow(topic, true)
                if (idx < this.vm.allTopics.length - 1) {
                  Divider()
                    .strokeWidth(0.5)
                    .color($r('app.color.border_subtle'))
                    .margin({ left: DesignTokens.SPACE_XL, right: DesignTokens.SPACE_XL })
                }
              }
              .width('100%')
            }
          }, (topic: SubjectTopicItem, idx: number) => topic.topicId.length > 0 ? `sts_${topic.topicId}` : `sts_idx_${idx}`)

          if (!this.vm.isLoadingTopics && this.vm.topicsError.length === 0) {
            ListItem() {
              Text(`共 ${this.vm.allTopics.length} 个讨论`)
                .fontSize(11)
                .fontColor($r('app.color.text_tertiary'))
                .width('100%')
                .textAlign(TextAlign.Center)
                .padding({ top: DesignTokens.SPACE_MD, bottom: DesignTokens.SPACE_MD })
            }
          }
        }
      }
      .width('100%')
      .layoutWeight(1)
      .cachedCount(6, true)
      .contentEndOffset(DesignTokens.PAGE_MARGIN_BOTTOM + 12)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    } else if (this.activeDetailSheetKey === 'summary') {
      List({ space: 0 }) {
        if (this.vm.subject.infobox.length === 0) {
          ListItem() {
            Text('暂无 Infobox 信息')
              .fontSize(13)
              .fontColor($r('app.color.text_tertiary'))
              .width('100%')
              .textAlign(TextAlign.Center)
              .padding({ top: 48, bottom: 48 })
          }
        } else {
          ForEach(this.vm.subject.infobox, (row: InfoboxRow, idx: number) => {
            ListItem() {
              Column({ space: DesignTokens.SPACE_SM_XS }) {
                if (idx > 0) {
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))
                }
                Row({ space: DesignTokens.SPACE_MD }) {
                  Text(row.key)
                    .fontSize(12)
                    .fontColor($r('app.color.text_tertiary'))
                    .width(88)
                  Text(row.value)
                    .fontSize(13)
                    .fontColor($r('app.color.text_primary'))
                    .layoutWeight(1)
                    .lineHeight(20)
                    .copyOption(CopyOptions.InApp)
                }
                .width('100%')
                .alignItems(VerticalAlign.Top)
              }
              .width('100%')
              .padding({
                left: DesignTokens.SPACE_XL,
                right: DesignTokens.SPACE_XL,
                top: idx === 0 ? DesignTokens.SPACE_MD : DesignTokens.SPACE_XS,
                bottom: DesignTokens.SPACE_XS
              })
            }
          }, (row: InfoboxRow, idx: number) => `sinfo_${idx}_${row.key}`)
        }
      }
      .width('100%')
      .layoutWeight(1)
      .cachedCount(10, true)
      .contentEndOffset(DesignTokens.PAGE_MARGIN_BOTTOM + 12)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    } else {
      Column({ space: DesignTokens.SPACE_SM }) {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.commentFilterChoices, (opt: FilterOption) => {
            Button(opt.label, {
              type: ButtonType.Capsule,
              buttonStyle: this.commentFilterKey === opt.key
                ? ButtonStyleMode.EMPHASIZED
                : ButtonStyleMode.NORMAL
            })
              .height(30)
              .fontSize(11)
              .fontColor(this.commentFilterKey === opt.key ? Color.White : $r('app.color.text_secondary'))
              .backgroundColor(this.commentFilterKey === opt.key
                ? this.session.accentColor()
                : $r('app.color.bg_surface_muted'))
              .padding({ left: 10, right: 10 })
              .margin({ right: DesignTokens.SPACE_SM_XS, bottom: DesignTokens.SPACE_XS })
              .onClick(() => {
                this.commentFilterKey = opt.key;
              })
          }, (opt: FilterOption) => `cmtf_${opt.key}_${this.commentFilterKey}`)
        }
        .width('100%')
        .padding({ left: DesignTokens.SPACE_XL, right: DesignTokens.SPACE_XL, top: DesignTokens.SPACE_SM })

        if (this.filteredComments().length === 0) {
          Text('当前筛选条件下暂无吐槽')
            .fontSize(13)
            .fontColor($r('app.color.text_tertiary'))
            .padding({ top: 32, bottom: 32 })
        } else {
          List({ space: 0 }) {
            ForEach(this.filteredComments(), (cmt: SubjectCommentItem, idx: number) => {
              ListItem() {
                Column() {
                  this.buildCommentRow(cmt, true)
                  if (idx < this.filteredComments().length - 1) {
                    Divider()
                      .strokeWidth(0.5)
                      .color($r('app.color.border_subtle'))
                      .margin({ left: DesignTokens.SPACE_XL, right: DesignTokens.SPACE_XL })
                  }
                }
                .width('100%')
              }
            }, (cmt: SubjectCommentItem) => `scs_${cmt.id}_${this.commentFilterKey}`)
          }
          .width('100%')
          .layoutWeight(1)
          .cachedCount(6, true)
          .contentEndOffset(DesignTokens.PAGE_MARGIN_BOTTOM + 12)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
        }
      }
      .width('100%')
      .layoutWeight(1)
    }
    }
    .width('100%')
    .height('100%')
  }

  // ==================== 1. 条目信息 ====================
  @Builder
  private buildHeroSection() {
    Row({ space: this.session.isSubjectDualPane() ? DesignTokens.SPACE_MD : DesignTokens.SPACE_LG }) {
      Stack() {
        BgmNetworkImage({
          imgUrl: this.vm.subject.coverUrl,
          imgWidth: 108,
          imgHeight: 152,
          imgRadius: DesignTokens.RADIUS_SM,
          fallbackIcon: $r('sys.symbol.picture'),
          fallbackIconSize: 28
        })
      }
      .onClick(() => {
        if (this.vm.subject.coverUrl.length > 0 || this.vm.subject.coverLargeUrl.length > 0) {
          this.showHdViewer = true;
        }
      })

      Column({ space: DesignTokens.SPACE_SM_XS }) {
        Column({ space: DesignTokens.SPACE_XXS }) {
          Text(this.vm.subject.displayTitle(this.session.settings.titleLanguage).length > 0
            ? this.vm.subject.displayTitle(this.session.settings.titleLanguage)
            : '正在加载条目信息…')
            .fontSize(19)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .maxLines(3)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .lineHeight(25)

          if (this.vm.subject.subTitle(this.session.settings.titleLanguage).length > 0) {
            Text(this.vm.subject.subTitle(this.session.settings.titleLanguage))
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .alignItems(HorizontalAlign.Start)

        if (this.vm.isLoadingDetail && this.vm.subject.ratingTotal === 0) {
          Row({ space: DesignTokens.SPACE_SM }) {
            LoadingProgress()
              .width(18)
              .height(18)
              .color(this.session.accentColor())
            Text('加载条目元数据…')
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
          }
          .padding({ top: DesignTokens.SPACE_XS })
        } else {
          Flex({ wrap: FlexWrap.Wrap }) {
            Text(SubjectTypeCode.label(this.vm.subject.subjectType))
              .fontSize(11)
              .fontColor(this.session.accentStrongColor())
              .backgroundColor(this.session.accentSoftColor())
              .padding({ left: 7, right: 7, top: 2, bottom: 2 })
              .borderRadius(4)
              .margin({ right: DesignTokens.SPACE_SM_XS, bottom: DesignTokens.SPACE_XS })

            if (this.vm.subject.platform.length > 0) {
              Text(this.vm.subject.platform)
                .fontSize(11)
                .fontColor($r('app.color.text_secondary'))
                .backgroundColor($r('app.color.bg_surface_muted'))
                .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                .borderRadius(4)
                .margin({ right: DesignTokens.SPACE_SM_XS, bottom: DesignTokens.SPACE_XS })
            }

            if (this.vm.subject.totalEpisodes > 0) {
              Text(`共 ${this.vm.subject.totalEpisodes} 话`)
                .fontSize(11)
                .fontColor($r('app.color.text_secondary'))
                .padding({ top: 2, bottom: 2 })
            }
          }

          if (this.vm.subject.airDate.length > 0) {
            Text(`放送 / 发行：${this.vm.subject.airDate}`)
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
          }

          BgmScoreBadge({
            score: this.vm.subject.score,
            rank: this.vm.subject.rank,
            compact: false
          })
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({
      left: this.primaryPaneMargin(),
      right: this.primaryPaneMargin(),
      top: DesignTokens.SPACE_SM,
      bottom: DesignTokens.SPACE_MD
    })
    .backgroundColor(Color.Transparent)
    .alignItems(VerticalAlign.Top)
  }

  // ==================== 2. 收藏（状态统计 + 单个收藏按钮） ====================
  @Builder
  private buildCollectionSection() {
    Column({ space: DesignTokens.SPACE_MD }) {
      this.buildSectionHeader('收藏', '全站收藏状态分布', true)

      if (this.vm.isLoadingDetail && this.vm.subject.wishCount === 0 && this.vm.subject.collectCount === 0 && this.vm.subject.doingCount === 0) {
        BgmSectionLoading({ message: '加载收藏统计…', minHeight: 46 })
      } else {
        Row({ space: this.session.isSubjectDualPane() ? DesignTokens.SPACE_XS : DesignTokens.SPACE_SM }) {
          this.buildStatCell('想看', this.vm.subject.wishCount, false)
          this.buildStatCell('在看', this.vm.subject.doingCount, true)
          this.buildStatCell('看过', this.vm.subject.collectCount, false)
          this.buildStatCell('搁置', this.vm.subject.onHoldCount, false)
          this.buildStatCell('抛弃', this.vm.subject.droppedCount, false)
        }
        .width('100%')
        .padding({ left: this.primaryPaneMargin(), right: this.primaryPaneMargin() })
      }

      Row({ space: DesignTokens.SPACE_SM }) {
        Button(this.collectionPrimaryLabel(), {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.EMPHASIZED,
          stateEffect: true
        })
          .layoutWeight(1)
          .height(42)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(Color.White)
          .backgroundColor(this.session.accentColor())
          .onClick(() => {
            ImmersiveHelper.triggerLightHaptic(this.session.settings.enableGridHaptic);
            this.openCollectionEditor();
          })

        if (!this.session.isLoggedIn) {
          Button('云端同步', {
            type: ButtonType.Capsule,
            buttonStyle: ButtonStyleMode.NORMAL,
            stateEffect: true
          })
            .height(42)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.bg_surface'))
            .padding({ left: DesignTokens.SPACE_LG, right: DesignTokens.SPACE_LG })
            .onClick(() => {
              this.navPathStack.pushPathByName(RouteNames.SETTINGS, null);
            })
        }
      }
      .width('100%')
      .padding({ left: this.primaryPaneMargin(), right: this.primaryPaneMargin() })

      if (this.session.isLoggedIn && this.vm.userComment.length > 0) {
        Text(`我的短评：${this.vm.userComment}`)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .lineHeight(18)
          .width('100%')
          .padding({ left: this.primaryPaneMargin(), right: this.primaryPaneMargin() })
      }
    }
    .width('100%')
    .padding({ top: DesignTokens.SPACE_MD, bottom: DesignTokens.SPACE_LG })
    .backgroundColor(Color.Transparent)
  }

  @Builder
  private buildStatCell(label: string, count: number, highlight: boolean) {
    Column({ space: DesignTokens.SPACE_XXS }) {
      Text(`${count}`)
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(highlight ? $r('app.color.bgm_blue') : $r('app.color.text_primary'))
        .maxLines(1)
      Text(label)
        .fontSize(11)
        .fontColor($r('app.color.text_tertiary'))
        .maxLines(1)
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
  }

  // ==================== 3. 章节（仅格子，右侧渐隐+三角引导左滑） ====================
  @Builder
  private buildEpisodesSection() {
    Column({ space: DesignTokens.SPACE_SM }) {
      this.buildSectionHeader('章节', this.vm.episodes.length > 0 ? `共 ${this.vm.episodes.length} 话` : '')

      if (this.vm.isLoadingEpisodes && this.vm.episodes.length === 0) {
        BgmSectionLoading({ message: '加载章节列表…', minHeight: 58 })
      } else if (this.vm.episodes.length === 0) {
        this.buildInlineError(this.vm.episodesError.length > 0 ? this.vm.episodesError : '暂无章节数据')
      } else {
        RightSwipeHintWrap({
          fadeHeightFallback: 68,
          onTrigger: () => {
            this.openDefaultEpisodeDetail();
          }
        }) {
          Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
            ForEach(this.vm.episodes, (ep: EpisodeItem) => {
              Column() {
                BgmEpisodeGridCell({
                  episode: ep,
                  onTapEpisode: (target: EpisodeItem) => {
                    this.handleTapEpisode(target);
                  },
                  onLongPressEpisode: (target: EpisodeItem) => {
                    this.openEpisodeActionMenu(target);
                  }
                })
              }
              .margin({ right: DesignTokens.SPACE_SM_XS, bottom: DesignTokens.SPACE_SM_XS })
            }, (ep: EpisodeItem) => `dep_${ep.id}_${ep.userStatus}`)
          }
          .width('100%')
          .padding({ left: this.pageMargin(), right: this.pageMargin() })
        }
      }
    }
    .width('100%')
    .padding({ top: DesignTokens.SPACE_MD, bottom: DesignTokens.SPACE_MD })
    .backgroundColor(Color.Transparent)
    .gesture(
      PanGesture({ direction: PanDirection.Horizontal, distance: 12 })
        .onActionEnd((event: GestureEvent) => {
          if (event.offsetX < -48) {
            this.openDefaultEpisodeDetail();
          }
        })
    )
  }

  // ==================== 4. 标签 ====================
  @Builder
  private buildTagsSection() {
    Column({ space: DesignTokens.SPACE_SM }) {
      this.buildSectionHeader('标签', '点击按标签浏览', true)

      if (this.vm.isLoadingDetail && this.vm.subject.tags.length === 0) {
        BgmSectionLoading({ message: '加载标签…', minHeight: 54 })
      } else if (this.vm.subject.tags.length === 0) {
        Text('暂无标签')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .padding({ left: this.primaryPaneMargin(), right: this.primaryPaneMargin(), top: DesignTokens.SPACE_XS, bottom: DesignTokens.SPACE_XS })
      } else {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.vm.subject.tags, (tag: SubjectTagItem) => {
            Row({ space: DesignTokens.SPACE_XS }) {
              Text(tag.name)
                .fontSize(12)
                .fontColor($r('app.color.text_primary'))
              Text(`${tag.count}`)
                .fontSize(11)
                .fontColor($r('app.color.text_tertiary'))
            }
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .margin({ right: DesignTokens.SPACE_SM, bottom: DesignTokens.SPACE_SM })
            .backgroundColor($r('app.color.bg_surface'))
            .borderRadius(DesignTokens.RADIUS_PILL)
            .onClick(() => {
              this.pushTagBrowser(tag.name);
            })
          }, (tag: SubjectTagItem) => `tag_${tag.name}`)
        }
        .width('100%')
        .padding({ left: this.primaryPaneMargin(), right: this.primaryPaneMargin() })
      }
    }
    .width('100%')
    .padding({ top: DesignTokens.SPACE_MD, bottom: DesignTokens.SPACE_SM })
    .backgroundColor(Color.Transparent)
    .alignItems(HorizontalAlign.Start)
  }

  // ==================== 5. 简介（底部渐隐展开 + 右侧渐隐三角左滑） ====================
  @Builder
  private buildSummarySection() {
    Column({ space: DesignTokens.SPACE_XS }) {
      this.buildSectionHeader('简介', '')

      if (this.vm.isLoadingDetail && this.vm.subject.summary.length === 0) {
        BgmSectionLoading({ message: '加载简介…', minHeight: 72 })
      } else if (this.vm.subject.summary.length === 0) {
        Text('暂无简介')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .padding({ left: this.pageMargin(), right: this.pageMargin(), top: DesignTokens.SPACE_SM, bottom: DesignTokens.SPACE_SM })
      } else {
        Stack({ alignContent: Alignment.Bottom }) {
          RightSwipeHintWrap({
            fadeHeightFallback: 112,
            onTrigger: () => {
              this.openSectionDetailSheet('summary');
            }
          }) {
            Column() {
              Text(this.vm.subject.summary)
                .fontSize(14)
                .fontColor($r('app.color.text_secondary'))
                .lineHeight(22)
                .width('100%')
                .maxLines(this.vm.summaryExpanded ? 80 : this.session.settings.subjectSummaryLines)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
            .padding({
              left: this.pageMargin(),
              right: this.pageMargin(),
              top: DesignTokens.SPACE_XS,
              bottom: this.vm.summaryExpanded ? DesignTokens.SPACE_XS : DesignTokens.SPACE_SM
            })
          }

          if (!this.vm.summaryExpanded) {
            this.buildFadeOverlay()
          }
        }
        .width('100%')
        .clip(true)

        FadeExpandToggle({
          expanded: this.vm.summaryExpanded,
          reduceMotion: this.session.settings.reduceMotion,
          onToggle: () => {
            this.vm.toggleSummary();
          }
        })
      }
    }
    .width('100%')
    .padding({ top: DesignTokens.SPACE_MD, bottom: DesignTokens.SPACE_XS })
    .backgroundColor(Color.Transparent)
    .gesture(
      PanGesture({ direction: PanDirection.Horizontal, distance: 12 })
        .onActionEnd((event: GestureEvent) => {
          if (event.offsetX < -48) {
            this.openSectionDetailSheet('summary');
          }
        })
    )
  }

  // ==================== 6. 评分（无左滑箭头提示与半模态面板） ====================
  @Builder
  private buildRatingSection() {
    Column({ space: DesignTokens.SPACE_SM }) {
      this.buildSectionHeader('评分', this.vm.subject.ratingTotal > 0 ? `${this.vm.subject.ratingTotal} 人评` : '', true)

      if (this.vm.isLoadingDetail && this.vm.subject.ratingTotal === 0) {
        BgmSectionLoading({ message: '加载评分分布…', minHeight: 88 })
      } else if (this.vm.subject.ratingTotal === 0) {
        this.buildInlineError(this.vm.errorMessage.length > 0 ? this.vm.errorMessage : '暂无评分数据', true)
      } else {
        Column({ space: DesignTokens.SPACE_XS }) {
          Row({ space: this.session.isSubjectDualPane() ? DesignTokens.SPACE_XS : DesignTokens.SPACE_SM_XS }) {
            ForEach(this.vm.subject.ratingBuckets, (bucket: RatingBucket) => {
              Column({ space: DesignTokens.SPACE_XS }) {
                Stack({ alignContent: Alignment.Bottom }) {
                  Column()
                    .width(14)
                    .height(64)
                    .borderRadius(4)
                    .backgroundColor($r('app.color.bg_surface_muted'))
                  Column()
                    .width(14)
                    .height(Math.max(4, Math.round(bucket.ratio * 64)))
                    .borderRadius(4)
                    .backgroundColor(bucket.score >= 8 ? this.session.accentColor() : $r('app.color.ep_watched_bg'))
                }
                Text(`${bucket.score}`)
                  .fontSize(10)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Center)
            }, (bucket: RatingBucket) => `rb_${bucket.score}`)
          }
          .width('100%')
          .padding({ top: DesignTokens.SPACE_XS, bottom: DesignTokens.SPACE_XS })

          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween, alignItems: ItemAlign.Center }) {
            Text(`平均 ${this.vm.subject.score.toFixed(1)} · 标准差 ${this.vm.ratingStdDev.toFixed(2)} · ${SubjectDetailViewModel.controversyLabel(this.vm.ratingStdDev)}`)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .margin({ right: DesignTokens.SPACE_SM })
            if (this.vm.userRate > 0) {
              Text(`我的评分 ${this.vm.userRate}`)
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.session.accentStrongColor())
            }
          }
          .width('100%')
        }
        .width('100%')
        .padding({ left: this.primaryPaneMargin(), right: this.primaryPaneMargin() })
      }
    }
    .width('100%')
    .padding({ top: DesignTokens.SPACE_MD, bottom: DesignTokens.SPACE_MD })
    .backgroundColor(Color.Transparent)
  }

  // ==================== 7. 角色 ====================
  @Builder
  private buildCharactersSection() {
    Column({ space: DesignTokens.SPACE_SM }) {
      this.buildSectionHeader('角色', this.vm.characters.length > 0 ? `${this.vm.characters.length} 位登场角色` : '')

      if (this.vm.isLoadingChars && this.vm.characters.length === 0) {
        BgmSectionLoading({ message: '加载角色阵容…', minHeight: 106 })
      } else if (this.vm.characters.length === 0) {
        this.buildInlineError(this.vm.charsError.length > 0 ? this.vm.charsError : '暂无角色信息')
      } else {
        List({ space: DesignTokens.SPACE_MD_SM }) {
          ForEach(this.vm.characters, (ch: CharacterItem) => {
            ListItem() {
              Column({ space: DesignTokens.SPACE_XS }) {
                BgmNetworkImage({
                  imgUrl: ch.avatarUrl,
                  imgWidth: 64,
                  imgHeight: 64,
                  imgRadius: 32,
                  fallbackIcon: $r('sys.symbol.person_fill'),
                  fallbackIconSize: 24
                })
                Text(ch.name)
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width(72)
                  .textAlign(TextAlign.Center)
                Text(ch.relation)
                  .fontSize(10)
                  .fontColor($r('app.color.text_tertiary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width(72)
                  .textAlign(TextAlign.Center)
              }
              .width(72)
              .alignItems(HorizontalAlign.Center)
              .onClick(() => {
                this.pushCharacterDetail(ch);
              })
            }
          }, (ch: CharacterItem) => `ch_${ch.id}_${ch.relation}`)
        }
        .listDirection(Axis.Horizontal)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .contentStartOffset(this.pageMargin())
        .contentEndOffset(this.pageMargin())
        .width('100%')
        .height(106)
      }
    }
    .width('100%')
    .padding({ top: DesignTokens.SPACE_MD, bottom: DesignTokens.SPACE_MD })
    .backgroundColor(Color.Transparent)
  }

  // ==================== 8. 制作人员（与角色一致的横向圆形头像列表） ====================
  @Builder
  private buildStaffSection() {
    Column({ space: DesignTokens.SPACE_SM }) {
      this.buildSectionHeader('制作人员', this.vm.staffList.length > 0 ? `${this.vm.staffList.length} 位 Staff` : '')

      if (this.vm.isLoadingStaff && this.vm.staffList.length === 0) {
        BgmSectionLoading({ message: '加载制作人员…', minHeight: 106 })
      } else if (this.vm.staffList.length === 0) {
        this.buildInlineError(this.vm.staffError.length > 0 ? this.vm.staffError : '暂无制作人员信息')
      } else {
        List({ space: DesignTokens.SPACE_MD_SM }) {
          ForEach(this.vm.staffList, (st: StaffItem) => {
            ListItem() {
              Column({ space: DesignTokens.SPACE_XS }) {
                BgmNetworkImage({
                  imgUrl: st.avatarUrl,
                  imgWidth: 64,
                  imgHeight: 64,
                  imgRadius: 32,
                  fallbackIcon: $r('sys.symbol.person_fill'),
                  fallbackIconSize: 24
                })
                Text(st.name)
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width(72)
                  .textAlign(TextAlign.Center)
                Text(st.relation)
                  .fontSize(10)
                  .fontColor($r('app.color.text_tertiary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width(72)
                  .textAlign(TextAlign.Center)
              }
              .width(72)
              .alignItems(HorizontalAlign.Center)
              .onClick(() => {
                this.pushPersonDetail(st);
              })
            }
          }, (st: StaffItem) => `st_${st.id}_${st.relation}`)
        }
        .listDirection(Axis.Horizontal)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .contentStartOffset(this.pageMargin())
        .contentEndOffset(this.pageMargin())
        .width('100%')
        .height(106)
      }
    }
    .width('100%')
    .padding({ top: DesignTokens.SPACE_MD, bottom: DesignTokens.SPACE_MD })
    .backgroundColor(Color.Transparent)
  }

  // ==================== 9. 取景地标（右上角导航至 anitabi） ====================
  @Builder
  private buildLandmarksSection() {
    Column({ space: DesignTokens.SPACE_SM }) {
      Row({ space: DesignTokens.SPACE_SM }) {
        Text('取景地标')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text(this.vm.anitabi.pointsLength > 0
          ? (this.vm.anitabi.city.length > 0 ? `${this.vm.anitabi.city} · ${this.vm.anitabi.pointsLength} 处` : `共 ${this.vm.anitabi.pointsLength} 处`)
          : 'Anitabi 圣地巡礼')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)

        Row({ space: DesignTokens.SPACE_XS }) {
          SymbolGlyph($r('sys.symbol.paperplane'))
            .fontSize(13)
            .fontColor([this.session.accentStrongColor()])
          Text('Anitabi')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.session.accentStrongColor())
        }
        .padding({ left: 10, right: 10, top: 5, bottom: 5 })
        .backgroundColor(this.session.accentSoftColor())
        .borderRadius(DesignTokens.RADIUS_PILL)
        .onClick(() => {
          this.openExternalUrl(this.vm.anitabi.mapUrl);
        })
      }
      .width('100%')
      .padding({ left: this.pageMargin(), right: this.pageMargin() })
      .alignItems(VerticalAlign.Center)

      if (this.vm.isLoadingAnitabi && this.vm.anitabi.points.length === 0) {
        BgmSectionLoading({ message: '加载 Anitabi 取景地标…', minHeight: 112 })
      } else if (this.vm.anitabi.points.length > 0) {
        List({ space: DesignTokens.SPACE_MD_SM }) {
          ForEach(this.vm.anitabi.points, (pt: AnitabiPointItem) => {
            ListItem() {
              Column({ space: DesignTokens.SPACE_XS }) {
                BgmNetworkImage({
                  imgUrl: pt.imageUrl,
                  imgWidth: 164,
                  imgHeight: 96,
                  imgRadius: DesignTokens.RADIUS_SM,
                  fallbackIcon: $r('sys.symbol.map'),
                  fallbackIconSize: 22
                })
                Text(pt.displayName())
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width(164)
                if (pt.epLabel().length > 0) {
                  Text(pt.epLabel())
                    .fontSize(10)
                    .fontColor($r('app.color.text_tertiary'))
                    .maxLines(1)
                    .width(164)
                } else if (pt.origin.length > 0) {
                  Text(pt.origin)
                    .fontSize(10)
                    .fontColor($r('app.color.text_tertiary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width(164)
                }
              }
              .width(164)
              .alignItems(HorizontalAlign.Start)
              .onClick(() => {
                this.openExternalUrl(pt.originUrl);
              })
            }
          }, (pt: AnitabiPointItem) => `ani_${pt.id}`)
        }
        .listDirection(Axis.Horizontal)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .contentStartOffset(this.pageMargin())
        .contentEndOffset(this.pageMargin())
        .width('100%')
        .height(142)
      } else {
        Text('Anitabi 暂未收录该条目地标，点击右上角可前往查看或贡献。')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .padding({ left: this.pageMargin(), right: this.pageMargin(), top: DesignTokens.SPACE_XS, bottom: DesignTokens.SPACE_XS })
      }
    }
    .width('100%')
    .padding({ top: DesignTokens.SPACE_MD, bottom: DesignTokens.SPACE_MD })
    .backgroundColor(Color.Transparent)
  }

  // ==================== 10. 关联 ====================
  @Builder
  private buildRelationsSection() {
    Column({ space: DesignTokens.SPACE_SM }) {
      this.buildSectionHeader('关联', this.vm.relations.length > 0 ? `${this.vm.relations.length} 个相关条目` : '')

      if (this.vm.isLoadingRelations && this.vm.relations.length === 0) {
        BgmSectionLoading({ message: '加载关联条目…', minHeight: 120 })
      } else if (this.vm.relations.length === 0) {
        this.buildInlineError(this.vm.relationsError.length > 0 ? this.vm.relationsError : '暂无关联条目')
      } else {
        List({ space: DesignTokens.SPACE_MD_SM }) {
          ForEach(this.vm.relations, (rel: RelatedSubjectItem) => {
            ListItem() {
              Column({ space: DesignTokens.SPACE_XS }) {
                BgmNetworkImage({
                  imgUrl: rel.coverUrl,
                  imgWidth: 92,
                  imgHeight: 128,
                  imgRadius: DesignTokens.RADIUS_SM,
                  fallbackIcon: $r('sys.symbol.picture'),
                  fallbackIconSize: 20
                })
                Text(rel.relation)
                  .fontSize(10)
                  .fontColor(this.session.accentStrongColor())
                  .maxLines(1)
                Text(rel.displayTitle(this.session.settings.titleLanguage))
                  .fontSize(12)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .lineHeight(16)
                  .width(92)
              }
              .width(92)
              .alignItems(HorizontalAlign.Start)
              .onClick(() => {
                this.pushRelatedSubject(rel);
              })
            }
          }, (rel: RelatedSubjectItem) => `rel_${rel.id}_${rel.relation}`)
        }
        .listDirection(Axis.Horizontal)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .contentStartOffset(this.pageMargin())
        .contentEndOffset(this.pageMargin())
        .width('100%')
        .height(186)
      }
    }
    .width('100%')
    .padding({ top: DesignTokens.SPACE_MD, bottom: DesignTokens.SPACE_MD })
    .backgroundColor(Color.Transparent)
  }

  // ==================== 11. 日志（底部渐隐 + 右侧渐隐三角左滑，点击半模态直达全文） ====================
  @Builder
  private buildBlogRow(blog: ChannelBlogItem, maxSummaryLines: number = 2, insideSheet: boolean = false) {
    Row({ space: DesignTokens.SPACE_MD }) {
      if (blog.coverUrl.length > 0) {
        BgmNetworkImage({
          imgUrl: blog.coverUrl,
          imgWidth: 44,
          imgHeight: 44,
          imgRadius: DesignTokens.RADIUS_SM,
          fallbackIcon: $r('sys.symbol.doc_text'),
          fallbackIconSize: 18
        })
      }
      Column({ space: DesignTokens.SPACE_XS }) {
        Text(blog.title)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (blog.summary.length > 0) {
          Text(blog.summary)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(maxSummaryLines)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .lineHeight(17)
        }
        Row({ space: DesignTokens.SPACE_SM }) {
          if (blog.authorName.length > 0) {
            Text(blog.authorName)
              .fontSize(11)
              .fontColor(this.session.accentStrongColor())
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          } else {
            Blank()
          }
          if (blog.timeText.length > 0) {
            Text(TimeFormatHelper.formatDisplayTime(blog.timeText, this.session.settings.timeDisplayMode))
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .flexShrink(0)
          }
          if (blog.replyText.length > 0) {
            Text(blog.replyText)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .flexShrink(0)
          }
        }
        .width('100%')
        .clip(true)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({
      left: insideSheet ? DesignTokens.SPACE_XL : this.pageMargin(),
      right: insideSheet ? DesignTokens.SPACE_XL : this.pageMargin(),
      top: DesignTokens.SPACE_MD_SM,
      bottom: DesignTokens.SPACE_MD_SM
    })
    .alignItems(VerticalAlign.Top)
    .onClick(() => {
      this.openDirectBlogSheet(blog, insideSheet);
    })
  }

  @Builder
  private buildBlogsSection() {
    Column({ space: DesignTokens.SPACE_XS }) {
      this.buildSectionHeader('日志', this.vm.blogs.length > 0 ? `${this.vm.blogs.length} 篇影评` : '')

      if (this.vm.isLoadingBoard && this.vm.blogs.length === 0) {
        BgmSectionLoading({ message: '加载影评日志…', minHeight: 88 })
      } else if (this.vm.blogs.length === 0) {
        this.buildInlineError(this.vm.boardError.length > 0 ? this.vm.boardError : '暂无日志')
      } else {
        Stack({ alignContent: Alignment.Bottom }) {
          RightSwipeHintWrap({
            fadeHeightFallback: 180,
            onTrigger: () => {
              this.openSectionDetailSheet('blogs');
            }
          }) {
            Column({ space: 0 }) {
              ForEach(
                this.vm.blogs.slice(0, this.session.settings.subjectBlogPreviewCount),
                (blog: ChannelBlogItem, idx: number) => {
                  Column() {
                    this.buildBlogRow(blog, 2, false)
                    if (idx < Math.min(this.vm.blogs.length, this.session.settings.subjectBlogPreviewCount) - 1) {
                      Divider()
                        .strokeWidth(0.5)
                        .color($r('app.color.border_subtle'))
                        .margin({ left: this.pageMargin(), right: this.pageMargin() })
                    }
                  }
                },
                (blog: ChannelBlogItem) => `sb_${blog.id}`
              )
            }
            .width('100%')
          }

          if (this.vm.blogs.length > Math.max(1, this.session.settings.subjectBlogPreviewCount - 1)) {
            this.buildFadeOverlay()
          }
        }
        .width('100%')
        .clip(true)
      }
    }
    .width('100%')
    .padding({ top: DesignTokens.SPACE_MD, bottom: DesignTokens.SPACE_MD })
    .backgroundColor(Color.Transparent)
    .gesture(
      PanGesture({ direction: PanDirection.Horizontal, distance: 12 })
        .onActionEnd((event: GestureEvent) => {
          if (event.offsetX < -48 && this.vm.blogs.length > 0) {
            this.openSectionDetailSheet('blogs');
          }
        })
    )
  }

  // ==================== 12. 帖子（底部渐隐 + 右侧渐隐三角左滑，点击半模态直达全文） ====================
  @Builder
  private buildTopicRow(topic: SubjectTopicItem, insideSheet: boolean = false) {
    Row({ space: DesignTokens.SPACE_MD_SM }) {
      Column({ space: DesignTokens.SPACE_XS }) {
        Text(topic.title)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Row({ space: DesignTokens.SPACE_SM }) {
          if (topic.authorName.length > 0) {
            Text(topic.authorName)
              .fontSize(11)
              .fontColor($r('app.color.text_secondary'))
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
              .flexShrink(0)
          }
        }
        .width('100%')
        .clip(true)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Text(`+${topic.replyCount}`)
        .fontSize(11)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.session.accentStrongColor())
        .backgroundColor(this.session.accentSoftColor())
        .padding({ left: 8, right: 8, top: 3, bottom: 3 })
        .borderRadius(DesignTokens.RADIUS_PILL)
        .flexShrink(0)
    }
    .width('100%')
    .padding({
      left: insideSheet ? DesignTokens.SPACE_XL : this.pageMargin(),
      right: insideSheet ? DesignTokens.SPACE_XL : this.pageMargin(),
      top: DesignTokens.SPACE_MD_SM,
      bottom: DesignTokens.SPACE_MD_SM
    })
    .onClick(() => {
      this.openDirectTopicSheet(topic, insideSheet);
    })
  }

  @Builder
  private buildTopicsSection() {
    Column({ space: DesignTokens.SPACE_XS }) {
      this.buildSectionHeader('帖子', this.vm.topics.length > 0 ? `${this.vm.topics.length} 个讨论` : '')

      if (this.vm.isLoadingBoard && this.vm.topics.length === 0) {
        BgmSectionLoading({ message: '加载讨论帖子…', minHeight: 88 })
      } else if (this.vm.topics.length === 0) {
        this.buildInlineError(this.vm.boardError.length > 0 ? this.vm.boardError : '暂无讨论帖子')
      } else {
        Stack({ alignContent: Alignment.Bottom }) {
          RightSwipeHintWrap({
            fadeHeightFallback: 180,
            onTrigger: () => {
              this.openSectionDetailSheet('topics');
            }
          }) {
            Column({ space: 0 }) {
              ForEach(
                this.vm.topics.slice(0, this.session.settings.subjectTopicPreviewCount),
                (topic: SubjectTopicItem, idx: number) => {
                  Column() {
                    this.buildTopicRow(topic, false)
                    if (idx < Math.min(this.vm.topics.length, this.session.settings.subjectTopicPreviewCount) - 1) {
                      Divider()
                        .strokeWidth(0.5)
                        .color($r('app.color.border_subtle'))
                        .margin({ left: this.pageMargin(), right: this.pageMargin() })
                    }
                  }
                },
                (topic: SubjectTopicItem) => `st_${topic.topicId}`
              )
            }
            .width('100%')
          }

          if (this.vm.topics.length > Math.max(1, this.session.settings.subjectTopicPreviewCount - 1)) {
            this.buildFadeOverlay()
          }
        }
        .width('100%')
        .clip(true)
      }
    }
    .width('100%')
    .padding({ top: DesignTokens.SPACE_MD, bottom: DesignTokens.SPACE_MD })
    .backgroundColor(Color.Transparent)
    .gesture(
      PanGesture({ direction: PanDirection.Horizontal, distance: 12 })
        .onActionEnd((event: GestureEvent) => {
          if (event.offsetX < -48 && this.vm.topics.length > 0) {
            this.openSectionDetailSheet('topics');
          }
        })
    )
  }

  // ==================== 13. 吐槽（底部渐隐 + 右侧渐隐三角左滑） ====================
  @Builder
  private buildCommentRow(cmt: SubjectCommentItem, copyable: boolean = false) {
    Row({ space: DesignTokens.SPACE_MD_SM }) {
      BgmNetworkImage({
        imgUrl: cmt.userAvatar,
        imgWidth: 34,
        imgHeight: 34,
        imgRadius: 17,
        fallbackIcon: $r('sys.symbol.person_fill'),
        fallbackIconSize: 15
      })

      Column({ space: DesignTokens.SPACE_XS }) {
        Row({ space: DesignTokens.SPACE_SM_XS }) {
          Text(cmt.userName.length > 0 ? cmt.userName : 'Bangumi 成员')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)

          if (cmt.rating > 0) {
            Row({ space: DesignTokens.SPACE_XXS }) {
              SymbolGlyph($r('sys.symbol.star_fill'))
                .fontSize(10)
                .fontColor([$r('app.color.bgm_star')])
              Text(`${cmt.rating}`)
                .fontSize(11)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.bgm_star'))
            }
            .flexShrink(0)
          }

          if (cmt.statusText.length > 0) {
            Text(cmt.statusText)
              .fontSize(10)
              .fontColor(this.session.accentStrongColor())
              .backgroundColor(this.session.accentSoftColor())
              .padding({ left: 5, right: 5, top: 1, bottom: 1 })
              .borderRadius(4)
              .flexShrink(0)
          }

          if (cmt.timeText.length > 0) {
            Text(TimeFormatHelper.formatDisplayTime(cmt.timeText, this.session.settings.timeDisplayMode))
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .flexShrink(0)
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Text(cmt.content)
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .lineHeight(20)
          .copyOption(copyable ? CopyOptions.InApp : CopyOptions.None)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({
      left: copyable ? DesignTokens.SPACE_XL : this.pageMargin(),
      right: copyable ? DesignTokens.SPACE_XL : this.pageMargin(),
      top: DesignTokens.SPACE_MD_SM,
      bottom: DesignTokens.SPACE_MD_SM
    })
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  private buildCommentsSection() {
    Column({ space: DesignTokens.SPACE_XS }) {
      this.buildSectionHeader('吐槽', this.vm.comments.length > 0 ? `最新 ${this.vm.comments.length} 条` : '')

      if (this.vm.isLoadingComments && this.vm.comments.length === 0) {
        BgmSectionLoading({ message: '加载吐槽短评…', minHeight: 96 })
      } else if (this.vm.comments.length === 0) {
        this.buildInlineError(this.vm.commentsError.length > 0 ? this.vm.commentsError : '暂无吐槽')
      } else {
        Stack({ alignContent: Alignment.Bottom }) {
          RightSwipeHintWrap({
            fadeHeightFallback: 200,
            onTrigger: () => {
              this.openSectionDetailSheet('comments');
            }
          }) {
            Column({ space: 0 }) {
              ForEach(
                this.vm.comments.slice(0, this.session.settings.subjectCommentPreviewCount),
                (cmt: SubjectCommentItem, idx: number) => {
                  Column() {
                    this.buildCommentRow(cmt, false)
                    if (idx < Math.min(this.vm.comments.length, this.session.settings.subjectCommentPreviewCount) - 1) {
                      Divider()
                        .strokeWidth(0.5)
                        .color($r('app.color.border_subtle'))
                        .margin({ left: this.pageMargin(), right: this.pageMargin() })
                    }
                  }
                },
                (cmt: SubjectCommentItem) => cmt.id
              )
            }
            .width('100%')
          }

          if (this.vm.comments.length > Math.max(1, this.session.settings.subjectCommentPreviewCount - 1)) {
            this.buildFadeOverlay()
          }
        }
        .width('100%')
        .clip(true)
      }
    }
    .width('100%')
    .padding({ top: DesignTokens.SPACE_MD, bottom: DesignTokens.SPACE_MD })
    .backgroundColor(Color.Transparent)
    .gesture(
      PanGesture({ direction: PanDirection.Horizontal, distance: 12 })
        .onActionEnd((event: GestureEvent) => {
          if (event.offsetX < -48 && this.vm.comments.length > 0) {
            this.openSectionDetailSheet('comments');
          }
        })
    )
  }

  // ==================== Body Layouts ====================

  private shouldShowOrderedSection(secKey: string): boolean {
    if (!this.session.settings.isSubjectSectionEnabled(secKey)) {
      return false;
    }
    if (secKey === 'anitabi') {
      return this.showLandmarksSection();
    }
    return true;
  }

  @Builder
  private buildOrderedSectionContent(secKey: string) {
    if (secKey === 'characters') {
      this.buildCharactersSection()
    } else if (secKey === 'staff') {
      this.buildStaffSection()
    } else if (secKey === 'anitabi') {
      this.buildLandmarksSection()
    } else if (secKey === 'relations') {
      this.buildRelationsSection()
    } else if (secKey === 'blogs') {
      this.buildBlogsSection()
    } else if (secKey === 'topics') {
      this.buildTopicsSection()
    } else if (secKey === 'comments') {
      this.buildCommentsSection()
    }
  }

  @Builder
  private buildSingleColumnBody() {
    List({ space: 0, scroller: this.scroller }) {
      ListItem() {
        Column()
          .width('100%')
          .height(this.topBarHeight() + DesignTokens.SPACE_XS)
      }

      // 1. 条目信息（始终预占位）
      ListItem() {
        this.buildHeroSection()
      }
      ListItem() {
        this.buildSectionDivider()
      }

      // 2. 收藏（含 5 态统计与收藏按钮）
      ListItem() {
        this.buildCollectionSection()
      }

      // 3. 章节（仅格子，右侧渐隐+三角引导左滑）
      ListItem() {
        this.buildSectionDivider()
      }
      ListItem() {
        this.buildEpisodesSection()
      }

      // 4. 标签
      ListItem() {
        this.buildSectionDivider()
      }
      ListItem() {
        this.buildTagsSection()
      }

      // 5. 简介
      ListItem() {
        this.buildSectionDivider()
      }
      ListItem() {
        this.buildSummarySection()
      }

      // 6. 评分
      ListItem() {
        this.buildSectionDivider()
      }
      ListItem() {
        this.buildRatingSection()
      }

      // 7..13 可配置显示与排序板块（角色 / 制作人员 / 取景地标 / 关联 / 日志 / 帖子 / 吐槽）
      ForEach(this.session.settings.subjectSectionOrder, (secKey: string) => {
        if (this.shouldShowOrderedSection(secKey)) {
          ListItem() {
            Column() {
              this.buildSectionDivider()
              this.buildOrderedSectionContent(secKey)
            }
            .width('100%')
          }
        }
      }, (secKey: string) => `sec_s_${secKey}`)
    }
    .width('100%')
    .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
    .height('100%')
    .clip(false)
    .cachedCount(6, true)
    .contentEndOffset(DesignTokens.pageContentEndOffset(this.session.bottomAvoidHeight))
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
  }

  @Builder
  private buildDualPaneBody() {
    Row({ space: 0 }) {
      // Left rail: 条目信息 + 收藏 + 标签 + 评分
      List({ space: 0, scroller: this.leftScroller }) {
        ListItem() {
          Column()
            .width('100%')
            .height(this.topBarHeight() + DesignTokens.SPACE_XS)
        }
        ListItem() {
          this.buildHeroSection()
        }
        ListItem() {
          this.buildSectionDivider(true)
        }
        ListItem() {
          this.buildCollectionSection()
        }
        ListItem() {
          this.buildSectionDivider(true)
        }
        ListItem() {
          this.buildTagsSection()
        }
        ListItem() {
          this.buildSectionDivider(true)
        }
        ListItem() {
          this.buildRatingSection()
        }
      }
      .width('38%')
      .constraintSize({ minWidth: 320, maxWidth: 420 })
      .height('100%')
      .clip(false)
      .contentEndOffset(DesignTokens.pageContentEndOffset(this.session.bottomAvoidHeight))
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)

      Divider()
        .vertical(true)
        .strokeWidth(0.5)
        .color($r('app.color.border_subtle'))
        .height('100%')

      // Right column: 章节 + 简介 + 可配置排序板块
      List({ space: 0, scroller: this.scroller }) {
        ListItem() {
          Column()
            .width('100%')
            .height(this.topBarHeight() + DesignTokens.SPACE_XS)
        }
        ListItem() {
          this.buildEpisodesSection()
        }
        ListItem() {
          this.buildSectionDivider()
        }
        ListItem() {
          this.buildSummarySection()
        }
        ForEach(this.session.settings.subjectSectionOrder, (secKey: string) => {
          if (this.shouldShowOrderedSection(secKey)) {
            ListItem() {
              Column() {
                this.buildSectionDivider()
                this.buildOrderedSectionContent(secKey)
              }
              .width('100%')
            }
          }
        }, (secKey: string) => `sec_d_${secKey}`)
      }
      .layoutWeight(1)
      .height('100%')
      .clip(false)
      .cachedCount(6, true)
      .contentEndOffset(DesignTokens.pageContentEndOffset(this.session.bottomAvoidHeight))
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .alignItems(VerticalAlign.Top)
  }

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          if (this.session.isSubjectDualPane()) {
            this.buildDualPaneBody()
          } else {
            this.buildSingleColumnBody()
          }
        }
        .width('100%')
        .height('100%')
        .alignItems(HorizontalAlign.Center)
        .backgroundColor($r('app.color.bg_canvas'))

        Column()
          .width(0)
          .height(0)
          .hitTestBehavior(HitTestMode.None)
          .bindContentCover($$this.showHdViewer, this.buildHdViewerModal(), {
            modalTransition: ModalTransition.ALPHA
          })

        // Separate 0x0 sibling anchor nodes so each bindSheet stays independent and declarative.
        Column()
          .width(0)
          .height(0)
          .hitTestBehavior(HitTestMode.None)
          .bindSheet(
            $$this.showSectionDetailSheet,
            this.buildSectionDetailSheet(),
            this.buildOverlaySheetOptions(this.detailSheetTitle(), () => {
              this.showSectionDetailSheet = false;
            })
          )

        Column()
          .width(0)
          .height(0)
          .hitTestBehavior(HitTestMode.None)
          .bindSheet($$this.showCollectSheet, this.buildCollectionSheet(), {
            preferType: this.session.sheetPreferType(false),
            radius: ImmersiveHelper.buildSheetRadius(),
            detents: [SheetSize.MEDIUM, SheetSize.LARGE],
            dragBar: true,
            showClose: false,
            systemMaterial: ImmersiveHelper.buildSheetMaterial(this.session.settings.materialStyle),
            onDisappear: () => {
              this.showCollectSheet = false;
            }
          })

        Column()
          .width(0)
          .height(0)
          .hitTestBehavior(HitTestMode.None)
          .bindSheet($$this.showEpisodeSheet, this.buildEpisodeSheet(), {
            preferType: this.session.sheetPreferType(false),
            radius: ImmersiveHelper.buildSheetRadius(),
            detents: [SheetSize.FIT_CONTENT, SheetSize.MEDIUM],
            dragBar: true,
            showClose: false,
            systemMaterial: ImmersiveHelper.buildSheetMaterial(this.session.settings.materialStyle),
            onDisappear: () => {
              this.showEpisodeSheet = false;
            }
          })

        Column()
          .width(0)
          .height(0)
          .hitTestBehavior(HitTestMode.None)
          .bindSheet(
            $$this.showReaderSheet,
            this.buildReaderSheet(),
            this.buildOverlaySheetOptions(this.readerKind === 'blog' ? '日志详情' : '帖子详情', () => {
              this.showReaderSheet = false;
            })
          )
      }
      .width('100%')
      .height('100%')
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: false,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: this.vm.subject.displayTitle(this.session.settings.titleLanguage).length > 0
            ? this.vm.subject.displayTitle(this.session.settings.titleLanguage)
            : '条目详情'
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
    .bindToScrollable(this.session.isSubjectDualPane() ? [this.leftScroller, this.scroller] : [this.scroller])
    .withTheme({ enableThemeColorMode: true })
    .backgroundColor($r('app.color.bg_canvas'))
    .systemTransition(this.session.settings.reduceMotion
      ? NavigationSystemTransitionType.FADE
      : NavigationSystemTransitionType.DEFAULT)
    .scale({ x: this.transitionScaleX, y: this.transitionScaleY })
    .translate({ x: this.transitionTx, y: this.transitionTy })
    .borderRadius(this.transitionRadius)
    .clip(this.isLongTakeActive)
    .opacity(this.transitionOpacity)
    .onSizeChange((_oldSize: SizeOptions, newSize: SizeOptions) => {
      if (typeof newSize.width === 'number' && newSize.width > 0) {
        this.hostWidthVp = newSize.width;
      }
      if (typeof newSize.height === 'number' && newSize.height > 0) {
        this.hostHeightVp = newSize.height;
      }
    })
    .onReady((ctx: NavDestinationContext) => {
      this.navPathStack = ctx.pathStack;
      this.navDestId = ctx.navDestinationId ?? '';
      if (this.navDestId.length > 0) {
        LongTakeTransitionManager.getInstance().registerTarget(this.navDestId, {
          onEnter: (rect: CardRectSnapshot, onComplete: () => void) => {
            this.runLongTakeEnter(rect, onComplete);
          },
          onExit: (rect: CardRectSnapshot, onComplete: () => void) => {
            this.runLongTakeExit(rect, onComplete);
          }
        });
      }
      const param: SubjectDetailRouteParam | undefined = ctx.pathInfo.param as SubjectDetailRouteParam | undefined;
      if (param !== undefined && param.subjectId > 0) {
        this.lastSubjectId = param.subjectId;
        this.lastTitleHint = param.titleHint ?? '';
        this.lastCoverHint = param.coverHint ?? '';
        this.vm.load(param.subjectId, this.lastTitleHint, this.lastCoverHint);
      }
    })
  }
}
