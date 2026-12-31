import {
  BottomBuilderShowType,
  HdsNavDestination,
  HdsNavDestinationTitleMode,
  HideMode
} from '@kit.UIDesignKit';
import { ChannelMeta, RouteNames } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import {
  ChannelTagItem,
  SubjectDetailRouteParam,
  SubjectItem,
  TagBrowserRouteParam
} from '../model/BangumiModels';
import { BangumiRepository, PagedResult, RepoResponse } from '../model/BangumiRepository';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { LongTakeTransitionManager } from '../utils/LongTakeTransition';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import {
  BgmEmptyView,
  BgmErrorView,
  BgmImmersiveRefresh,
  BgmLoadingView,
  BgmNativeChipBar
} from '../views/components/CommonComponents';
import { SubjectRankRow } from '../views/components/SubjectCard';

@Builder
export function TagBrowserPageBuilder() {
  TagBrowserPage()
}

@ComponentV2
struct TagBrowserPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();

  @Local channelSlug: string = 'anime';
  @Local activeTag: string = '';
  @Local searchText: string = '';
  @Local tags: ChannelTagItem[] = [];
  @Local subjects: SubjectItem[] = [];
  @Local total: number = 0;
  @Local isLoadingTags: boolean = false;
  @Local isLoadingSubjects: boolean = false;
  @Local isRefreshing: boolean = false;
  @Local errorMessage: string = '';

  private readonly slugs: string[] = ChannelMeta.ALL_SLUGS;
  private readonly slugLabels: string[] = ['动画', '书籍', '游戏', '音乐', '三次元'];

  private async loadTags(isRefresh: boolean = false): Promise<void> {
    const cacheKey: string = `tag_cloud_${this.channelSlug}`;
    if (!isRefresh) {
      const cached: ChannelTagItem[] | null = await BangumiRepository.loadCachedJsonAsync<ChannelTagItem[]>(cacheKey);
      if (cached !== null && cached.length > 0) {
        this.tags = cached;
      } else {
        this.isLoadingTags = true;
      }
    }
    this.errorMessage = '';
    const res: RepoResponse<ChannelTagItem[]> = await BangumiRepository.fetchTagCloud(this.channelSlug);
    if (res.ok) {
      this.tags = res.data;
      if (res.data.length > 0) {
        BangumiRepository.saveCachedJson<ChannelTagItem[]>(cacheKey, res.data);
      }
    } else if (this.tags.length === 0) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoadingTags = false;
    this.isRefreshing = false;
  }

  private async loadSubjectsForTag(tagName: string, isRefresh: boolean = false): Promise<void> {
    const trimmed: string = tagName.trim();
    this.activeTag = trimmed;
    if (trimmed.length === 0) {
      this.subjects = [];
      this.total = 0;
      this.isRefreshing = false;
      return;
    }
    const cacheKey: string = `tag_sub_${this.channelSlug}_${trimmed}`;
    if (!isRefresh) {
      const cached: SubjectItem[] = await BangumiRepository.loadCachedSubjectsAsync(cacheKey);
      if (cached.length > 0) {
        this.subjects = cached;
      } else {
        this.isLoadingSubjects = true;
      }
    }
    this.errorMessage = '';
    const typeCode: number = ChannelMeta.slugToTypeCode(this.channelSlug);
    const res: RepoResponse<PagedResult<SubjectItem>> = await BangumiRepository.fetchSubjectsByTag(
      typeCode,
      trimmed,
      'rank',
      24,
      0
    );
    if (res.ok) {
      this.subjects = res.data.items;
      this.total = res.data.total;
      if (res.data.items.length > 0) {
        BangumiRepository.saveCachedJson<SubjectItem[]>(cacheKey, res.data.items);
      }
    } else if (this.subjects.length === 0) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoadingSubjects = false;
    this.isRefreshing = false;
  }

  private openSubject(s: SubjectItem, cardId: string): void {
    if (cardId.length > 0) {
      LongTakeTransitionManager.getInstance().captureCardRect(this.getUIContext(), cardId, DesignTokens.RADIUS_MD);
    }
    const param: SubjectDetailRouteParam = {
      subjectId: s.id,
      titleHint: s.nameCn.length > 0 ? s.nameCn : s.name,
      coverHint: s.coverUrl,
      sourceCardId: cardId
    };
    this.navPathStack.pushPathByName(RouteNames.SUBJECT_DETAIL, param);
  }

  private topBarHeight(): number {
    return ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, true);
  }

  private baseGridSidePadding(): number {
    const margin: number = DesignTokens.pageMargin(this.session.contentBreakpoint);
    const avail: number = this.session.contentWidthVp;
    if (avail > DesignTokens.CONTENT_MAX_WIDTH_GRID + margin * 2) {
      return Math.floor((avail - DesignTokens.CONTENT_MAX_WIDTH_GRID) / 2);
    }
    return margin;
  }

  private leftGridPadding(): number {
    return Math.max(this.baseGridSidePadding(), this.session.leftAvoidWidth);
  }

  private rightGridPadding(): number {
    return Math.max(this.baseGridSidePadding(), this.session.rightAvoidWidth);
  }

  private useTwoLanes(): boolean {
    return this.activeTag.length > 0 && this.subjects.length > 0 && this.session.isContentWide();
  }

  @Builder
  private buildTagSearchHeader() {
    Column() {
      Column()
        .width('100%')
        .height(this.topBarHeight() + 4)

      Column() {
        Row({ space: 8 }) {
          Search({ value: this.searchText, placeholder: '输入标签名称直接检索…' })
            .layoutWeight(1)
            .height(40)
            .caretStyle({ color: this.session.accentColor() })
            .cancelButton({ style: CancelButtonStyle.INPUT })
            .onChange((val: string) => {
              this.searchText = val;
            })
            .onSubmit((val: string) => {
              this.loadSubjectsForTag(val);
            })

          if (this.activeTag.length > 0) {
            Button('返回标签云', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
              .height(36)
              .fontSize(12)
              .padding({ left: 12, right: 12 })
              .onClick(() => {
                this.activeTag = '';
                this.subjects = [];
                this.total = 0;
              })
          }
        }
        .width('100%')
        .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .padding({ top: 4, bottom: this.session.settings.listSpace() })
    }
    .width('100%')
  }

  @Builder
  private buildChannelBar() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        BgmNativeChipBar({
          labels: this.slugLabels,
          selectedIndex: Math.max(0, this.slugs.indexOf(this.channelSlug)),
          inTitleBar: true,
          verticalPadding: 6,
          onSelectIndex: (idx: number) => {
            if (idx >= 0 && idx < this.slugs.length) {
              this.channelSlug = this.slugs[idx];
              this.activeTag = '';
              this.subjects = [];
              this.loadTags();
            }
          }
        })
      }
      .width('100%')
      .height(48)
      .justifyContent(FlexAlign.Center)
    }
    .width('100%')
    .height('100%')
    .clip(true)
  }

  build() {
    HdsNavDestination() {
      BgmImmersiveRefresh({
        refreshing: this.isRefreshing,
        topOffset: this.topBarHeight(),
        onRefresh: () => {
          this.isRefreshing = true;
          if (this.activeTag.length > 0) {
            this.loadSubjectsForTag(this.activeTag, true);
          } else {
            this.loadTags(true);
          }
        }
      }) {
        List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
          ListItemGroup({
            header: this.buildTagSearchHeader(),
            space: this.session.settings.listSpace()
          }) {
            if (this.activeTag.length > 0) {
              if (this.isLoadingSubjects && this.subjects.length === 0) {
                ListItem() {
                  BgmLoadingView({ message: `正在检索标签「${this.activeTag}」…` })
                }
              } else if (this.errorMessage.length > 0 && this.subjects.length === 0) {
                ListItem() {
                  BgmErrorView({
                    message: this.errorMessage,
                    onRetry: () => {
                      this.loadSubjectsForTag(this.activeTag);
                    }
                  })
                }
              } else if (this.subjects.length === 0) {
                ListItem() {
                  BgmEmptyView({ title: `标签「${this.activeTag}」暂无结果`, subtitle: '可尝试其他标签或切换频道' })
                }
              } else {
                ForEach(this.subjects, (item: SubjectItem, idx: number) => {
                  ListItem() {
                    SubjectRankRow({
                      subject: item,
                      displayOrder: idx + 1,
                      cardIdPrefix: 'tagsub',
                      onTapSubject: (s: SubjectItem, cardId: string) => {
                        this.openSubject(s, cardId);
                      }
                    })
                  }
                }, (item: SubjectItem) => `tagsub_${item.id}`)
              }
            } else {
              if (this.isLoadingTags && this.tags.length === 0) {
                ListItem() {
                  BgmLoadingView({ message: `加载${ChannelMeta.slugToLabel(this.channelSlug)}热门标签云…` })
                }
              } else if (this.errorMessage.length > 0 && this.tags.length === 0) {
                ListItem() {
                  BgmErrorView({
                    message: this.errorMessage,
                    onRetry: () => {
                      this.loadTags();
                    }
                  })
                }
              } else {
                ListItem() {
                  Column() {
                    Flex({ wrap: FlexWrap.Wrap }) {
                      ForEach(this.tags, (tag: ChannelTagItem) => {
                        Button(tag.count > 0 ? `${tag.name} ${tag.count}` : tag.name, {
                          type: ButtonType.Capsule,
                          buttonStyle: ButtonStyleMode.NORMAL
                        })
                          .height(34)
                          .fontSize(tag.level <= 2 ? 13 : 12)
                          .fontWeight(tag.level <= 2 ? FontWeight.Bold : FontWeight.Medium)
                          .fontColor(tag.level <= 2 ? this.session.accentStrongColor() : $r('app.color.text_primary'))
                          .backgroundColor(tag.level <= 2 ? this.session.accentSoftColor() : $r('app.color.bg_surface'))
                          .padding({ left: 12, right: 12 })
                          .margin({ right: 8, bottom: 8 })
                          .onClick(() => {
                            this.searchText = tag.name;
                            this.loadSubjectsForTag(tag.name);
                          })
                      }, (tag: ChannelTagItem) => `tc_${this.channelSlug}_${tag.name}`)
                    }
                    .width('100%')
                    .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_SETTINGS })
                  }
                  .width('100%')
                  .alignItems(HorizontalAlign.Center)
                }
              }
            }
          }
        }
        .lanes(this.useTwoLanes() ? 2 : 1, 12)
        .width('100%')
        .height('100%')
        .padding({ left: this.leftGridPadding(), right: this.rightGridPadding() })
        .clip(false)
        .contentEndOffset(DesignTokens.pageContentEndOffset(this.session.bottomAvoidHeight))
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      }
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: false,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: this.activeTag.length > 0 ? `标签 · ${this.activeTag}` : '标签',
          subTitle: this.activeTag.length > 0 ? `共 ${this.total} 条目` : `${ChannelMeta.slugToLabel(this.channelSlug)}热门标签云`
        },
        bottomBuilder: {
          builder: (): void => this.buildChannelBar(),
          height: 48,
          showType: BottomBuilderShowType.DIRECTLY_SHOW
        }
      }
    })
    .dynamicHideTitleBar({
      hideTitleArea: this.session.settings.autoHideBarsOnScroll,
      hideBottomBuilder: this.session.settings.autoHideBarsOnScroll,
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
      const p: TagBrowserRouteParam | null | undefined = ctx.pathInfo.param as TagBrowserRouteParam | null | undefined;
      if (p !== null && p !== undefined && p.channelSlug !== undefined && ChannelMeta.isValidSlug(p.channelSlug)) {
        this.channelSlug = p.channelSlug;
      }
      this.loadTags();
      if (p !== null && p !== undefined && p.initialTag !== undefined && p.initialTag.trim().length > 0) {
        this.searchText = p.initialTag.trim();
        this.loadSubjectsForTag(p.initialTag.trim());
      }
    })
  }
}
