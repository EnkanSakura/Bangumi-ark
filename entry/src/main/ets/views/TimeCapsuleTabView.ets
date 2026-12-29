import { DesignTokens } from '../common/DesignTokens';
import {
  CAPSULE_CATEGORY_OPTIONS,
  CapsuleCategoryOption,
  SubjectItem,
  TimelineEventItem,
  TimelineTargetItem
} from '../model/BangumiModels';
import { ScrollHideDetector } from '../utils/ImmersiveHelper';
import { TimeFormatHelper } from '../utils/TimeFormatHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { CapsuleFeedState, TimeCapsuleViewModel } from '../viewmodel/TimeCapsuleViewModel';
import {
  BgmEmptyView,
  BgmErrorView,
  BgmImmersiveRefresh,
  BgmLoadingView
} from './components/CommonComponents';
import { BgmNetworkImage } from './components/BgmNetworkImage';

function firstNonEmpty(a: string, b: string, c: string = ''): string {
  const ta: string = a.trim();
  if (ta.length > 0) {
    return ta;
  }
  const tb: string = b.trim();
  if (tb.length > 0) {
    return tb;
  }
  return c.trim();
}

function eventTargetsFingerprint(evt: TimelineEventItem): string {
  const list: TimelineTargetItem[] = evt.targets ?? [];
  if (list.length === 0) {
    return `${evt.eventKind ?? ''}_${evt.subjectId}_${evt.blogId ?? 0}_${evt.topicId ?? 0}_${evt.characterId ?? 0}_${evt.personId ?? 0}_${evt.catalogId ?? 0}_${evt.groupSlug ?? ''}_${evt.targetUserId ?? ''}`;
  }
  const parts: string[] = [];
  for (let i: number = 0; i < list.length; i++) {
    const t: TimelineTargetItem = list[i];
    parts.push(`${t.kind}:${t.id}:${t.slug}:${t.image.length > 0 ? 1 : 0}`);
  }
  return parts.join(',');
}

function makeFallbackTarget(
  kind: string,
  id: number,
  slug: string,
  title: string,
  subtitle: string,
  image: string,
  topicType: string,
  webUrl: string
): TimelineTargetItem {
  const item: TimelineTargetItem = {
    kind: kind,
    id: id,
    slug: slug,
    title: title,
    subtitle: subtitle,
    image: image,
    topicType: topicType,
    webUrl: webUrl
  };
  return item;
}

function resolveEventTargets(evt: TimelineEventItem): TimelineTargetItem[] {
  if (evt.targets !== undefined && Array.isArray(evt.targets) && evt.targets.length > 0) {
    return evt.targets;
  }
  if ((evt.blogId ?? 0) > 0) {
    return [makeFallbackTarget(
      'blog',
      evt.blogId ?? 0,
      '',
      firstNonEmpty(evt.blogTitle ?? '', evt.actionText, `日志 #${evt.blogId ?? 0}`),
      '',
      firstNonEmpty(evt.eventImage ?? '', evt.subjectCover),
      '',
      evt.webUrl ?? ''
    )];
  }
  if ((evt.topicId ?? 0) > 0) {
    return [makeFallbackTarget(
      'topic',
      evt.topicId ?? 0,
      '',
      firstNonEmpty(evt.topicTitle ?? '', evt.actionText, `话题 #${evt.topicId ?? 0}`),
      firstNonEmpty(evt.groupName ?? '', evt.subjectTitle),
      firstNonEmpty(evt.eventImage ?? '', evt.subjectCover),
      firstNonEmpty(evt.topicType ?? '', 'group'),
      evt.webUrl ?? ''
    )];
  }
  if ((evt.eventKind ?? '') === 'person' && (evt.personId ?? 0) > 0) {
    return [makeFallbackTarget(
      'person',
      evt.personId ?? 0,
      '',
      firstNonEmpty(evt.subjectTitle, evt.actionText, `人物 #${evt.personId ?? 0}`),
      '',
      evt.eventImage ?? '',
      '',
      evt.webUrl ?? ''
    )];
  }
  if ((evt.characterId ?? 0) > 0) {
    return [makeFallbackTarget(
      'character',
      evt.characterId ?? 0,
      '',
      firstNonEmpty(evt.subjectTitle, evt.actionText, `角色 #${evt.characterId ?? 0}`),
      '',
      evt.eventImage ?? '',
      '',
      evt.webUrl ?? ''
    )];
  }
  if ((evt.personId ?? 0) > 0) {
    return [makeFallbackTarget(
      'person',
      evt.personId ?? 0,
      '',
      firstNonEmpty(evt.subjectTitle, evt.actionText, `人物 #${evt.personId ?? 0}`),
      '',
      evt.eventImage ?? '',
      '',
      evt.webUrl ?? ''
    )];
  }
  if ((evt.catalogId ?? 0) > 0) {
    return [makeFallbackTarget(
      'catalog',
      evt.catalogId ?? 0,
      '',
      firstNonEmpty(evt.catalogTitle ?? '', evt.actionText, `目录 #${evt.catalogId ?? 0}`),
      '',
      evt.eventImage ?? '',
      '',
      evt.webUrl ?? ''
    )];
  }
  if ((evt.groupSlug ?? '').trim().length > 0) {
    return [makeFallbackTarget(
      'group',
      0,
      (evt.groupSlug ?? '').trim(),
      firstNonEmpty(evt.groupName ?? '', evt.actionText, evt.groupSlug ?? ''),
      '',
      evt.eventImage ?? '',
      '',
      evt.webUrl ?? ''
    )];
  }
  if (evt.subjectId > 0) {
    return [makeFallbackTarget(
      'subject',
      evt.subjectId,
      '',
      firstNonEmpty(evt.subjectTitle, `条目 #${evt.subjectId}`),
      '',
      firstNonEmpty(evt.subjectCover, evt.eventImage ?? ''),
      '',
      evt.webUrl ?? ''
    )];
  }
  if ((evt.targetUserName ?? '').trim().length > 0 || (evt.eventKind ?? '') === 'relation') {
    const uid: string = (evt.targetUserId ?? '').trim();
    return [makeFallbackTarget(
      'relation',
      0,
      uid,
      firstNonEmpty(evt.targetUserName ?? '', uid, 'Bangumi 成员'),
      uid.length > 0 ? `@${uid}` : '好友关系动态',
      evt.eventImage ?? '',
      '',
      evt.webUrl ?? ''
    )];
  }
  return [];
}

@ComponentV2
struct CapsuleTargetRow {
  @Require @Param target: TimelineTargetItem;
  @Require @Param evt: TimelineEventItem;
  @Require @Param rowId: string;
  @Event onOpenTarget: (target: TimelineTargetItem, evt: TimelineEventItem, cardId: string) => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();

  private badgeText(): string {
    const k: string = this.target.kind;
    if (k === 'blog') {
      return '日志';
    }
    if (k === 'topic') {
      return '话题';
    }
    if (k === 'character') {
      return '角色';
    }
    if (k === 'person') {
      return '人物';
    }
    if (k === 'catalog') {
      return '目录';
    }
    if (k === 'group') {
      return '小组';
    }
    if (k === 'subject') {
      return (this.evt.eventKind ?? '') === 'wiki' ? '维基' : '条目';
    }
    if (k === 'relation') {
      return '好友';
    }
    return '';
  }

  private subtitleText(): string {
    const sub: string = this.target.subtitle.trim();
    if (sub.length > 0) {
      return sub;
    }
    const k: string = this.target.kind;
    if (k === 'relation') {
      const uid: string = this.target.slug.trim();
      return uid.length > 0 ? `@${uid}` : '好友关系动态';
    }
    if (k === 'blog') {
      return '查看日志详情';
    }
    if (k === 'topic') {
      return '查看讨论详情';
    }
    if (k === 'character') {
      return '查看角色详情';
    }
    if (k === 'person') {
      return '查看人物详情';
    }
    if (k === 'catalog') {
      return '查看目录详情';
    }
    if (k === 'group') {
      return '查看小组详情';
    }
    return '查看条目详情';
  }

  private titleText(): string {
    if (this.target.title.trim().length > 0) {
      return this.target.title.trim();
    }
    if (this.target.slug.trim().length > 0) {
      return this.target.slug.trim();
    }
    if (this.target.id > 0) {
      return `${this.badgeText()} #${this.target.id}`;
    }
    return this.evt.actionText;
  }

  private thumbHeight(): number {
    const k: string = this.target.kind;
    if (k === 'relation' || k === 'group') {
      return 42;
    }
    return 54;
  }

  private thumbRadius(): number {
    const k: string = this.target.kind;
    if (k === 'relation') {
      return 21;
    }
    if (k === 'group') {
      return DesignTokens.RADIUS_SM;
    }
    return DesignTokens.RADIUS_XS;
  }

  private fallbackIcon(): Resource {
    const k: string = this.target.kind;
    if (k === 'blog') {
      return $r('sys.symbol.doc_text');
    }
    if (k === 'topic') {
      return $r('sys.symbol.message');
    }
    if (k === 'character' || k === 'person' || k === 'relation') {
      return $r('sys.symbol.person_fill');
    }
    if (k === 'catalog') {
      return $r('sys.symbol.folder');
    }
    if (k === 'group') {
      return $r('sys.symbol.person_2');
    }
    return $r('sys.symbol.picture');
  }

  private shouldShowImageBox(): boolean {
    const k: string = this.target.kind;
    return this.target.image.length > 0 ||
      k === 'relation' ||
      k === 'group' ||
      k === 'character' ||
      k === 'person';
  }

  private isClickable(): boolean {
    return this.target.kind !== 'relation' && this.target.kind.length > 0;
  }

  build() {
    Row({ space: 10 }) {
      if (this.shouldShowImageBox()) {
        BgmNetworkImage({
          imgUrl: this.target.image,
          imgWidth: 42,
          imgHeight: this.thumbHeight(),
          imgRadius: this.thumbRadius(),
          fallbackIcon: this.fallbackIcon(),
          fallbackIconSize: 16
        })
      } else {
        Stack({ alignContent: Alignment.Center }) {
          SymbolGlyph(this.fallbackIcon())
            .fontSize(17)
            .fontColor([this.session.accentStrongColor()])
        }
        .width(36)
        .height(36)
        .borderRadius(DesignTokens.RADIUS_XS)
        .backgroundColor(this.session.accentSoftColor())
      }

      Column({ space: 3 }) {
        Text(this.badgeText())
          .fontSize(10)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.session.accentStrongColor())
          .backgroundColor(this.session.accentSoftColor())
          .padding({ left: 5, right: 5, top: 1, bottom: 1 })
          .borderRadius(4)

        Text(this.titleText())
          .fontSize(this.session.settings.scaledFont(13))
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Text(this.subtitleText())
          .fontSize(11)
          .fontColor(this.isClickable() ? this.session.accentStrongColor() : $r('app.color.text_tertiary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (this.isClickable()) {
        SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(14)
          .fontColor([$r('app.color.text_tertiary')])
      }
    }
    .width('100%')
    .padding(8)
    .alignItems(VerticalAlign.Center)
    .id(this.rowId)
    .onClick(() => {
      if (this.isClickable()) {
        this.onOpenTarget(this.target, this.evt, this.rowId);
      }
    })
  }
}

@ComponentV2
struct CapsuleTargetsGroup {
  @Require @Param evt: TimelineEventItem;
  @Event onOpenTarget: (target: TimelineTargetItem, evt: TimelineEventItem, cardId: string) => void = () => {};

  private targetList(): TimelineTargetItem[] {
    return resolveEventTargets(this.evt);
  }

  private rowIdFor(target: TimelineTargetItem, idx: number): string {
    if (idx === 0 && target.kind === 'subject') {
      return `cap_sub_${this.evt.id}`;
    }
    return `cap_tgt_${this.evt.id}_${idx}`;
  }

  build() {
    if (this.targetList().length > 0) {
      Column({ space: 0 }) {
        ForEach(this.targetList(), (target: TimelineTargetItem, idx: number) => {
          Column({ space: 0 }) {
            if (idx > 0) {
              Divider()
                .strokeWidth(0.5)
                .color($r('app.color.border_subtle'))
                .margin({ left: 60, right: 10 })
            }
            CapsuleTargetRow({
              target: target,
              evt: this.evt,
              rowId: this.rowIdFor(target, idx),
              onOpenTarget: (t: TimelineTargetItem, e: TimelineEventItem, cid: string) => {
                this.onOpenTarget(t, e, cid);
              }
            })
          }
          .width('100%')
        }, (target: TimelineTargetItem, idx: number) => `${this.evt.id}_${target.kind}_${target.id}_${target.slug}_${idx}`)
      }
      .width('100%')
      .backgroundColor($r('app.color.bg_surface_muted'))
      .borderRadius(DesignTokens.RADIUS_SM)
    }
  }
}

@ComponentV2
struct CapsuleCategoryPage {
  @Require @Param vm: TimeCapsuleViewModel;
  @Require @Param categoryKey: string;
  @Require @Param pageIndex: number;
  @Param scroller: Scroller = new Scroller();
  @Param topContentOffset: number = 128;
  @Event onOpenTarget: (target: TimelineTargetItem, evt: TimelineEventItem, cardId: string) => void = () => {};
  @Event onOpenLogin: () => void = () => {};
  @Event onOpenSettings: () => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  private scrollDetector: ScrollHideDetector = new ScrollHideDetector();

  private currentState(): CapsuleFeedState {
    return this.vm.stateAt(this.vm.scope, this.pageIndex);
  }

  private needsCookieAuth(): boolean {
    if (this.vm.scope !== 'friends') {
      return false;
    }
    const st: CapsuleFeedState = this.currentState();
    return (st.needsLogin && st.authReason === 'cookie') || !this.session.hasWebCookie;
  }

  private needsTokenAuth(): boolean {
    if (this.vm.scope !== 'self') {
      return false;
    }
    const st: CapsuleFeedState = this.currentState();
    return (st.needsLogin && st.authReason === 'token') || this.session.currentUser.username.trim().length === 0;
  }

  private loadingMessage(): string {
    if (this.vm.scope === 'friends') {
      return '正在加载好友时间胶囊…';
    }
    if (this.vm.scope === 'self') {
      return '正在加载我的时间胶囊…';
    }
    return '正在连接全站时间胶囊…';
  }

  private emptyTitle(): string {
    if (this.vm.scope === 'friends') {
      return '暂无好友动态';
    }
    if (this.vm.scope === 'self') {
      return '暂无我的动态';
    }
    return '暂无全站动态';
  }

  private footerEndText(): string {
    if (this.vm.scope === 'friends') {
      return '已显示全部好友动态';
    }
    if (this.vm.scope === 'self') {
      return '已显示全部我的动态';
    }
    return '全站动态仅展示最新 20 条';
  }

  private cookiePromptSubtitle(): string {
    const msg: string = this.currentState().errorMessage;
    if (msg.length > 0) {
      return msg;
    }
    return '查看「好友」时间胶囊动态需先同步 bgm.tv 网页登录 Cookie（仅向官方域名携带，不写入日志）';
  }

  @Builder
  private buildEventRow(evt: TimelineEventItem) {
    Row({ space: 12 }) {
      Column({ space: 6 }) {
        BgmNetworkImage({
          imgUrl: evt.userAvatar,
          imgWidth: 36,
          imgHeight: 36,
          imgRadius: 18,
          fallbackIcon: $r('sys.symbol.person_fill'),
          fallbackIconSize: 17
        })

        Column()
          .width(2)
          .height(44)
          .borderRadius(1)
          .backgroundColor($r('app.color.border_subtle'))
      }
      .alignItems(HorizontalAlign.Center)

      Column({ space: 8 }) {
        Row() {
          Text(evt.userName.length > 0 ? evt.userName : 'Bangumi 成员')
            .fontSize(this.session.settings.scaledFont(14))
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)

          if (evt.timeText.length > 0) {
            Text(TimeFormatHelper.formatDisplayTime(evt.timeText, this.session.settings.timeDisplayMode))
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
          }
        }
        .width('100%')

        if (evt.actionText.length > 0) {
          Text(evt.actionText)
            .fontSize(this.session.settings.scaledFont(13))
            .fontColor($r('app.color.text_secondary'))
            .lineHeight(19)
        }

        if (evt.commentQuote.length > 0) {
          Text(evt.commentQuote)
            .fontSize(this.session.settings.scaledFont(12))
            .fontColor($r('app.color.text_secondary'))
            .lineHeight(18)
            .padding(10)
            .width('100%')
            .backgroundColor($r('app.color.bg_surface_muted'))
            .borderRadius(DesignTokens.RADIUS_SM)
        }

        CapsuleTargetsGroup({
          evt: evt,
          onOpenTarget: (t: TimelineTargetItem, e: TimelineEventItem, cid: string) => {
            this.onOpenTarget(t, e, cid);
          }
        })
      }
      .layoutWeight(1)
      .padding(this.session.settings.cardPadding())
      .backgroundColor($r('app.color.bg_surface'))
      .borderRadius(DesignTokens.RADIUS_MD)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
  }

  private hasFeedItems(): boolean {
    if (this.needsCookieAuth() || this.needsTokenAuth()) {
      return false;
    }
    return this.currentState().items.length > 0;
  }

  @Builder
  private buildTopSpacer() {
    Column()
      .width('100%')
      .height(Math.max(0, this.topContentOffset + 8))
  }

  @Builder
  private buildListFooter() {
    Column() {
      if (this.hasFeedItems()) {
        if (this.currentState().isLoadingMore) {
          Row({ space: 8 }) {
            LoadingProgress()
              .width(18)
              .height(18)
              .color(this.session.accentColor())
            Text('正在加载更多动态…')
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
          }
          .width('100%')
          .padding({ top: 14, bottom: 18 })
          .justifyContent(FlexAlign.Center)
        } else if (this.currentState().loadMoreError.length > 0) {
          Column({ space: 8 }) {
            Text(this.currentState().loadMoreError)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
            Button('重试加载更多', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
              .height(32)
              .fontSize(12)
              .onClick(() => {
                this.vm.loadMore(this.categoryKey);
              })
          }
          .width('100%')
          .padding({ top: 12, bottom: 18 })
          .alignItems(HorizontalAlign.Center)
        } else if (this.currentState().hasMore) {
          Row() {
            Text('上拉加载更多')
              .fontSize(12)
              .fontColor(this.session.accentStrongColor())
          }
          .width('100%')
          .padding({ top: 12, bottom: 18 })
          .justifyContent(FlexAlign.Center)
          .onClick(() => {
            this.vm.loadMore(this.categoryKey);
          })
        } else {
          Row() {
            Text(this.footerEndText())
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
          }
          .width('100%')
          .padding({ top: 12, bottom: 18 })
          .justifyContent(FlexAlign.Center)
        }
      }
    }
    .width('100%')
  }

  build() {
    BgmImmersiveRefresh({
      refreshing: this.currentState().isRefreshing,
      topOffset: this.topContentOffset,
      onRefresh: () => {
        this.vm.refresh(this.categoryKey);
      }
    }) {
      List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
        ListItemGroup({
          header: this.buildTopSpacer(),
          footer: this.buildListFooter(),
          space: this.session.settings.listSpace()
        }) {
          if (this.needsCookieAuth()) {
            ListItem() {
              Column() {
                Column() {
                  BgmEmptyView({
                    title: '需要登录网页版 Bangumi',
                    subtitle: this.cookiePromptSubtitle(),
                    actionLabel: '前往网页登录',
                    onAction: () => {
                      this.onOpenLogin();
                    }
                  })
                }
                .width('100%')
                .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
          } else if (this.needsTokenAuth()) {
            ListItem() {
              Column() {
                Column() {
                  BgmEmptyView({
                    title: '需要绑定 Access Token',
                    subtitle: '查看「自己」的时间胶囊需先使用 Access Token 登录',
                    actionLabel: '前往设置绑定',
                    onAction: () => {
                      this.onOpenSettings();
                    }
                  })
                }
                .width('100%')
                .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
          } else if (this.currentState().errorMessage.length > 0 && this.currentState().items.length === 0) {
            ListItem() {
              Column() {
                Column() {
                  BgmErrorView({
                    message: this.currentState().errorMessage,
                    onRetry: () => {
                      this.vm.loadFeed(this.vm.scope, this.categoryKey, false);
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
                  BgmLoadingView({ message: this.loadingMessage() })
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
                    title: this.emptyTitle(),
                    subtitle: '下拉刷新重新获取时间胶囊动态'
                  })
                }
                .width('100%')
                .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
          } else {
            ForEach(this.currentState().items, (evt: TimelineEventItem) => {
              ListItem() {
                this.buildEventRow(evt)
              }
            }, (evt: TimelineEventItem) => `${this.vm.scope}_${this.categoryKey}_${evt.id}_${evt.timeText}_${evt.actionText.length}_${eventTargetsFingerprint(evt)}`)
          }
        }
      }
      .lanes(this.hasFeedItems() && this.session.isContentWide() ? 2 : 1, 12)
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
      .onReachEnd(() => {
        if (this.currentState().items.length > 0 &&
          this.currentState().hasMore &&
          !this.currentState().isLoading &&
          !this.currentState().isLoadingMore &&
          !this.currentState().isRefreshing &&
          !this.currentState().needsLogin &&
          this.currentState().loadMoreError.length === 0) {
          this.vm.loadMore(this.categoryKey);
        }
      })
      .onDidScroll((scrollOffset: number) => {
        if (this.vm.selectedCategoryIndex !== this.pageIndex) {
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
export struct TimeCapsuleTabView {
  @Param vm: TimeCapsuleViewModel = new TimeCapsuleViewModel();
  @Param scrollers: Scroller[] = [];
  @Param topContentOffset: number = 128;
  @Event onOpenTarget: (target: TimelineTargetItem, evt: TimelineEventItem, cardId: string) => void = () => {};
  @Event onOpenLogin: () => void = () => {};
  @Event onOpenSettings: () => void = () => {};

  private swiperController: SwiperController = new SwiperController();
  private readonly fallbackScroller: Scroller = new Scroller();
  private lastSwiperIndex: number = 0;

  aboutToAppear(): void {
    this.vm.ensureLoaded();
    this.lastSwiperIndex = this.vm.selectedCategoryIndex;
  }

  @Monitor('vm.selectedCategoryIndex')
  onCategoryIndexChanged(): void {
    const targetIdx: number = this.vm.selectedCategoryIndex;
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
      ForEach(CAPSULE_CATEGORY_OPTIONS, (cat: CapsuleCategoryOption, idx: number) => {
        CapsuleCategoryPage({
          vm: this.vm,
          categoryKey: cat.key,
          pageIndex: idx,
          scroller: this.scrollerFor(idx),
          topContentOffset: this.topContentOffset,
          onOpenTarget: (t: TimelineTargetItem, e: TimelineEventItem, cid: string) => {
            this.onOpenTarget(t, e, cid);
          },
          onOpenLogin: () => {
            this.onOpenLogin();
          },
          onOpenSettings: () => {
            this.onOpenSettings();
          }
        })
      }, (cat: CapsuleCategoryOption) => cat.key)
    }
    .index(this.vm.selectedCategoryIndex)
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
      this.vm.selectCategoryByIndex(index);
    })
  }
}

export function buildSubjectStubFromTarget(target: TimelineTargetItem): SubjectItem {
  const stub: SubjectItem = new SubjectItem();
  stub.id = target.id;
  stub.nameCn = target.title;
  stub.coverUrl = target.image;
  return stub;
}
