import { DesignTokens } from '../common/DesignTokens';
import {
  CalendarDayGroup,
  ChannelFeaturedItem,
  SubjectItem
} from '../model/BangumiModels';
import { ImmersiveHelper, ScrollHideDetector } from '../utils/ImmersiveHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { ChannelFeaturedSectionVM, DiscoverViewModel } from '../viewmodel/DiscoverViewModel';
import { BgmNetworkImage } from './components/BgmNetworkImage';
import {
  BgmErrorView,
  BgmImmersiveRefresh,
  BgmLoadingView
} from './components/CommonComponents';
import { SubjectPosterCard } from './components/SubjectCard';

export interface BasicNavEntry {
  key: string;
  label: string;
  icon: Resource;
}

export const BASIC_NAV_CATALOG: BasicNavEntry[] = [
  { key: 'rank', label: '排行榜', icon: $r('sys.symbol.ranking') },
  { key: 'new_season', label: '新番', icon: $r('sys.symbol.calendar') },
  { key: 'catalog', label: '目录', icon: $r('sys.symbol.folder') },
  { key: 'yearbook', label: '年鉴', icon: $r('sys.symbol.crown') },
  { key: 'tags', label: '标签', icon: $r('sys.symbol.bookmark') },
  { key: 'blog', label: '日志', icon: $r('sys.symbol.doc_text') },
  { key: 'group', label: '小组', icon: $r('sys.symbol.person_2') },
  { key: 'search', label: '搜索', icon: $r('sys.symbol.magnifyingglass') },
  { key: 'rakuen', label: '超展开', icon: $r('sys.symbol.message') },
  { key: 'timeline', label: '时光机', icon: $r('sys.symbol.clock') }
];

@ComponentV2
export struct DiscoverTabView {
  @Param vm: DiscoverViewModel = new DiscoverViewModel();
  @Param scroller: Scroller = new Scroller();
  @Param topContentOffset: number = 96;
  @Event onOpenSubject: (subject: SubjectItem, cardId: string, radiusVp: number) => void = () => {};
  @Event onOpenSearch: () => void = () => {};
  @Event onOpenChannel: (channelSlug: string) => void = () => {};
  @Event onOpenBasicFunction: (funcKey: string) => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  private scrollDetector: ScrollHideDetector = new ScrollHideDetector();
  private weekdayScroller: Scroller = new Scroller();
  private hasAutoScrolledWeekday: boolean = false;

  private activeBasicNavEntries(): BasicNavEntry[] {
    const keys: string[] = this.session.settings.activeOrderedBasicNav();
    const out: BasicNavEntry[] = [];
    for (let i: number = 0; i < keys.length; i++) {
      const k: string = keys[i];
      for (let j: number = 0; j < BASIC_NAV_CATALOG.length; j++) {
        if (BASIC_NAV_CATALOG[j].key === k) {
          out.push(BASIC_NAV_CATALOG[j]);
          break;
        }
      }
    }
    return out;
  }

  aboutToAppear(): void {
    this.vm.ensureLoaded();
    this.scheduleCenterSelectedWeekday();
  }

  @Monitor('vm.calendarDays', 'vm.selectedWeekdayId')
  onCalendarDaysChanged(): void {
    if (!this.hasAutoScrolledWeekday && this.vm.calendarDays.length > 0) {
      this.scheduleCenterSelectedWeekday();
    }
  }

  private scheduleCenterSelectedWeekday(): void {
    const idx: number = this.selectedWeekdayIndex();
    if (this.vm.calendarDays.length === 0) {
      return;
    }
    this.hasAutoScrolledWeekday = true;
    setTimeout(() => {
      try {
        this.weekdayScroller.scrollToIndex(idx, false, ScrollAlign.CENTER);
      } catch (e) {
        // Ignore if list not yet attached
      }
    }, 80);
  }

  private shortWeekdayName(day: CalendarDayGroup): string {
    if (day.cnName.startsWith('星期') && day.cnName.length >= 3) {
      return `周${day.cnName.substring(2)}`;
    }
    return day.cnName;
  }

  private selectedWeekdayIndex(): number {
    for (let i: number = 0; i < this.vm.calendarDays.length; i++) {
      if (this.vm.calendarDays[i].weekdayId === this.vm.selectedWeekdayId) {
        return i;
      }
    }
    return 0;
  }

  private isSingleRowBasicNav(): boolean {
    return this.session.isContentLarge() ||
      (this.session.isLargeScreen() && this.session.contentWidthVp >= 680);
  }

  private navColumnsCount(): number {
    const activeCount: number = this.activeBasicNavEntries().length;
    if (this.isSingleRowBasicNav()) {
      return Math.max(1, activeCount);
    }
    return this.session.settings.discoverBasicNavColumns === 4 ? 4 : 5;
  }

  private navColumnsTemplate(): string {
    const cols: number = this.navColumnsCount();
    const parts: string[] = [];
    for (let i: number = 0; i < cols; i++) {
      parts.push('1fr');
    }
    return parts.join(' ');
  }

  private navGridHeight(): number {
    const cols: number = this.navColumnsCount();
    const rows: number = Math.max(1, Math.ceil(this.activeBasicNavEntries().length / cols));
    return rows * 68 + Math.max(0, rows - 1) * 6;
  }

  private visibleFeaturedItems(sec: ChannelFeaturedSectionVM): ChannelFeaturedItem[] {
    const cap: number = this.session.settings.resolveFeaturedCount(this.session.contentBreakpoint);
    return sec.items.length > cap ? sec.items.slice(0, cap) : sec.items;
  }

  private openFeaturedSubject(item: ChannelFeaturedItem, cardId: string): void {
    const stub: SubjectItem = new SubjectItem();
    stub.id = item.subjectId;
    stub.subjectType = item.subjectType;
    stub.nameCn = item.name;
    stub.name = item.name;
    stub.coverUrl = item.coverUrl;
    this.onOpenSubject(stub, cardId, DesignTokens.RADIUS_SM);
  }

  @Builder
  private buildWeekdayStrip() {
    List({ space: 8, scroller: this.weekdayScroller }) {
      ForEach(this.vm.calendarDays, (day: CalendarDayGroup, idx: number) => {
        ListItem() {
          Button(this.shortWeekdayName(day), {
            type: ButtonType.Capsule,
            buttonStyle: this.vm.selectedWeekdayId === day.weekdayId
              ? ButtonStyleMode.EMPHASIZED
              : ButtonStyleMode.NORMAL
          })
            .height(32)
            .fontSize(12)
            .fontWeight(this.vm.selectedWeekdayId === day.weekdayId ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(this.vm.selectedWeekdayId === day.weekdayId
              ? Color.White
              : $r('app.color.text_secondary'))
            .backgroundColor(this.vm.selectedWeekdayId === day.weekdayId
              ? this.session.accentColor()
              : (this.session.isEffectiveDarkMode() ? '#28FFFFFF' : '#12000000'))
            .systemMaterial(ImmersiveHelper.buildTitleBarControlMaterial(
              this.session.settings.materialStyle,
              true,
              this.vm.selectedWeekdayId === day.weekdayId ? this.session.accentColor() : undefined
            ))
            .padding({ left: 14, right: 14 })
            .onClick(() => {
              this.vm.selectWeekday(day.weekdayId);
              try {
                this.weekdayScroller.scrollToIndex(idx, true, ScrollAlign.CENTER);
              } catch (e) {
                // Ignore
              }
            })
        }
      }, (day: CalendarDayGroup) => `wk_${day.weekdayId}`)
    }
    .listDirection(Axis.Horizontal)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
    .contentStartOffset(DesignTokens.pageMargin(this.session.contentBreakpoint))
    .contentEndOffset(DesignTokens.pageMargin(this.session.contentBreakpoint))
    .width('100%')
    .height(38)
  }

  @Builder
  private buildCalendarSection() {
    Column({ space: 6 }) {
      Row({ space: 8 }) {
        Text('每日放送')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text(`${this.vm.currentDaySubjects.length} 部播映中`)
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
        Blank()
      }
      .width('100%')
      .padding({
        left: DesignTokens.pageMargin(this.session.contentBreakpoint),
        right: DesignTokens.pageMargin(this.session.contentBreakpoint),
        top: 0,
        bottom: 2
      })
      .alignItems(VerticalAlign.Bottom)

      if (this.vm.calendarDays.length > 0) {
        this.buildWeekdayStrip()
      }

      if (this.vm.isLoadingCalendar && this.vm.calendarDays.length === 0) {
        BgmLoadingView({ message: '加载本周放送表…' })
      } else if (this.vm.calendarError.length > 0 && this.vm.calendarDays.length === 0) {
        BgmErrorView({
          message: this.vm.calendarError,
          onRetry: () => {
            this.vm.loadCalendar();
          }
        })
      } else {
        List({ space: DesignTokens.SPACE_MD_SM }) {
          ForEach(this.vm.currentDaySubjects, (item: SubjectItem) => {
            ListItem() {
              SubjectPosterCard({
                subject: item,
                cardIdPrefix: 'cal',
                onTapSubject: (s: SubjectItem, cardId: string) => {
                  this.onOpenSubject(s, cardId, DesignTokens.RADIUS_SM);
                }
              })
            }
          }, (item: SubjectItem) => `cal_${item.id}`)
        }
        .listDirection(Axis.Horizontal)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .cachedCount(6)
        .contentStartOffset(DesignTokens.pageMargin(this.session.contentBreakpoint))
        .contentEndOffset(DesignTokens.pageMargin(this.session.contentBreakpoint))
        .width('100%')
        .height(216)
      }
    }
    .width('100%')
    .padding({ top: 0, bottom: 6 })
    .backgroundColor(Color.Transparent)
  }

  @Builder
  private buildBasicFunctionNav() {
    Column({ space: 8 }) {
      Row() {
        Text('基本功能')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Blank()
        Text('Bangumi 快捷入口')
          .fontSize(11)
          .fontColor($r('app.color.text_tertiary'))
      }
      .width('100%')
      .padding({
        left: DesignTokens.pageMargin(this.session.contentBreakpoint),
        right: DesignTokens.pageMargin(this.session.contentBreakpoint)
      })

      Grid() {
        ForEach(this.activeBasicNavEntries(), (entry: BasicNavEntry) => {
          GridItem() {
            Column({ space: 6 }) {
              Stack({ alignContent: Alignment.Center }) {
                SymbolGlyph(entry.icon)
                  .fontSize(19)
                  .fontColor([this.session.accentStrongColor()])
              }
              .width(38)
              .height(38)
              .borderRadius(12)
              .backgroundColor(this.session.accentSoftColor())

              Text(entry.label)
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
            .height(68)
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
            .borderRadius(DesignTokens.RADIUS_SM)
            .onClick(() => {
              this.onOpenBasicFunction(entry.key);
            })
          }
        }, (entry: BasicNavEntry) => `bnav_${entry.key}`)
      }
      .columnsTemplate(this.navColumnsTemplate())
      .columnsGap(0)
      .rowsGap(6)
      .width('100%')
      .height(this.navGridHeight())
    }
    .width('100%')
    .padding({ top: 6, bottom: 6 })
    .backgroundColor(Color.Transparent)
  }

  @Builder
  private buildFeaturedCard(slug: string, item: ChannelFeaturedItem) {
    Column({ space: 6 }) {
      BgmNetworkImage({
        imgUrl: item.coverUrl,
        imgWidth: 106,
        imgHeight: 142,
        imgRadius: DesignTokens.RADIUS_SM,
        fallbackIcon: $r('sys.symbol.picture'),
        fallbackIconSize: 22
      })

      Text(item.name)
        .fontSize(this.session.settings.scaledFont(12))
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .lineHeight(16)
        .width(106)

      if (item.followText.length > 0) {
        Text(item.followText)
          .fontSize(10)
          .fontColor($r('app.color.text_tertiary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width(106)
      }
    }
    .width(106)
    .alignItems(HorizontalAlign.Start)
    .id(`ch_feat_${slug}_${item.subjectId}`)
    .onClick(() => {
      this.openFeaturedSubject(item, `ch_feat_${slug}_${item.subjectId}`);
    })
  }

  @Builder
  private buildChannelSection(sec: ChannelFeaturedSectionVM) {
    Column({ space: 6 }) {
      Row({ space: 8 }) {
        Text(sec.title)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))

        Text(`近期注目 · 前 ${this.visibleFeaturedItems(sec).length > 0 ? this.visibleFeaturedItems(sec).length : this.session.settings.resolveFeaturedCount(this.session.contentBreakpoint)}`)
          .fontSize(11)
          .fontColor($r('app.color.text_tertiary'))

        Blank()

        Row({ space: 4 }) {
          Text('频道')
            .fontSize(11)
            .fontColor($r('app.color.text_tertiary'))
          SymbolGlyph($r('sys.symbol.play_fill'))
            .fontSize(10)
            .fontColor([this.session.accentStrongColor()])
        }
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .padding({
        left: DesignTokens.pageMargin(this.session.contentBreakpoint),
        right: DesignTokens.pageMargin(this.session.contentBreakpoint),
        top: 4,
        bottom: 2
      })
      .id(`ch_hdr_${sec.slug}`)
      .onClick(() => {
        this.onOpenChannel(sec.slug);
      })

      if (sec.isLoading && sec.items.length === 0) {
        Row({ space: 8 }) {
          LoadingProgress()
            .width(20)
            .height(20)
            .color(this.session.accentColor())
          Text(`加载${sec.title}近期注目…`)
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .height(142)
        .padding({
          left: DesignTokens.pageMargin(this.session.contentBreakpoint),
          right: DesignTokens.pageMargin(this.session.contentBreakpoint)
        })
        .alignItems(VerticalAlign.Center)
      } else if (sec.errorMessage.length > 0 && sec.items.length === 0) {
        Row({ space: 10 }) {
          Text(sec.errorMessage)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Button('重试', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .height(28)
            .fontSize(12)
            .padding({ left: 12, right: 12 })
            .onClick(() => {
              this.vm.loadSingleChannel(sec, this.session.webCookie);
            })
        }
        .width('100%')
        .padding({
          left: DesignTokens.pageMargin(this.session.contentBreakpoint),
          right: DesignTokens.pageMargin(this.session.contentBreakpoint),
          top: 10,
          bottom: 10
        })
      } else {
        List({ space: DesignTokens.SPACE_MD_SM }) {
          ForEach(this.visibleFeaturedItems(sec), (item: ChannelFeaturedItem) => {
            ListItem() {
              this.buildFeaturedCard(sec.slug, item)
            }
          }, (item: ChannelFeaturedItem) => `feat_${sec.slug}_${item.subjectId}`)
        }
        .listDirection(Axis.Horizontal)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .cachedCount(6)
        .contentStartOffset(DesignTokens.pageMargin(this.session.contentBreakpoint))
        .contentEndOffset(DesignTokens.pageMargin(this.session.contentBreakpoint))
        .width('100%')
        .height(202)
      }
    }
    .width('100%')
    .padding({ top: 4, bottom: 6 })
    .backgroundColor(Color.Transparent)
  }

  build() {
    BgmImmersiveRefresh({
      refreshing: this.vm.isRefreshing,
      topOffset: this.topContentOffset,
      onRefresh: () => {
        this.vm.refreshAll();
      }
    }) {
      List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
        ListItem() {
          Column()
            .width('100%')
            .height(Math.max(0, this.topContentOffset + 4 - this.session.settings.listSpace()))
        }

        ListItem() {
          this.buildCalendarSection()
        }

        if (this.session.settings.showBasicFunctionNav) {
          ListItem() {
            this.buildBasicFunctionNav()
          }
        }

        ForEach(this.vm.channelSections, (sec: ChannelFeaturedSectionVM) => {
          ListItem() {
            this.buildChannelSection(sec)
          }
        }, (sec: ChannelFeaturedSectionVM) => `ch_sec_${sec.slug}_${this.session.contentBreakpoint}_${this.session.settings.discoverFeaturedCountMode}`)
      }
      .width('100%')
      .height('100%')
      .clip(false)
      .cachedCount(4, true)
      .contentEndOffset(DesignTokens.tabContentEndOffset(this.session.bottomAvoidHeight, this.session.hasBottomTabBar()))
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
