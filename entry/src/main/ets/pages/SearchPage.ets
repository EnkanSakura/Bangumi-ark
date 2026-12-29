import {
  BottomBuilderShowType,
  HdsNavDestination,
  HdsNavDestinationTitleMode,
  HideMode
} from '@kit.UIDesignKit';
import { FilterOption, RouteNames } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import { SubjectDetailRouteParam, SubjectItem } from '../model/BangumiModels';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { LongTakeTransitionManager } from '../utils/LongTakeTransition';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { SearchViewModel } from '../viewmodel/SearchViewModel';
import {
  BgmEmptyView,
  BgmErrorView,
  BgmLoadingView,
  BgmNativeChipBar,
  BgmNativeSegmentControl
} from '../views/components/CommonComponents';
import { SubjectRankRow } from '../views/components/SubjectCard';

@Builder
export function SearchPageBuilder() {
  SearchPage()
}

@ComponentV2
struct SearchPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();
  private vm: SearchViewModel = new SearchViewModel();

  aboutToAppear(): void {
    this.vm.init();
  }

  private openSubject(subject: SubjectItem, cardId: string = ''): void {
    if (cardId.length > 0) {
      LongTakeTransitionManager.getInstance().captureCardRect(this.getUIContext(), cardId, DesignTokens.RADIUS_MD);
    } else {
      LongTakeTransitionManager.getInstance().clearPending();
    }
    const param: SubjectDetailRouteParam = {
      subjectId: subject.id,
      titleHint: subject.displayTitle(this.session.settings.titleLanguage),
      coverHint: subject.coverUrl,
      sourceCardId: cardId
    };
    this.navPathStack.pushPathByName(RouteNames.SUBJECT_DETAIL, param);
  }

  private optionLabels(options: FilterOption[]): string[] {
    const out: string[] = [];
    for (let i: number = 0; i < options.length; i++) {
      out.push(options[i].label);
    }
    return out;
  }

  private selectedTypeIndex(): number {
    for (let i: number = 0; i < this.vm.typeOptions.length; i++) {
      if (this.vm.typeOptions[i].code === this.vm.selectedTypeCode) {
        return i;
      }
    }
    return 0;
  }

  private selectedSortIndex(): number {
    for (let i: number = 0; i < this.vm.sortOptions.length; i++) {
      if (this.vm.sortOptions[i].key === this.vm.selectedSort) {
        return i;
      }
    }
    return 0;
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
    return this.vm.hasSearched && this.vm.results.length > 0 && this.session.isContentWide();
  }

  @Builder
  private buildSearchHeader() {
    Column() {
      Column()
        .width('100%')
        .height(this.topBarHeight() + 4)

      Column() {
        Column({ space: 10 }) {
          Search({ value: this.vm.keyword, placeholder: '搜索番剧、书籍、游戏…' })
            .width('100%')
            .height(40)
            .searchButton('搜索', {
              fontSize: 13,
              fontColor: this.session.accentStrongColor()
            })
            .caretStyle({ color: this.session.accentColor() })
            .cancelButton({ style: CancelButtonStyle.INPUT })
            .onChange((val: string) => {
              this.vm.updateKeyword(val);
            })
            .onSubmit((val: string) => {
              this.vm.updateKeyword(val);
              this.vm.submitSearch(true);
            })

          if (this.vm.hasSearched && this.vm.results.length > 0) {
            Column({ space: 8 }) {
              Row() {
                Text(`共找到 ${this.vm.totalCount} 条相关结果`)
                  .fontSize(12)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .width('100%')

              BgmNativeSegmentControl({
                labels: this.optionLabels(this.vm.sortOptions),
                selectedIndex: this.selectedSortIndex(),
                onSelectIndex: (idx: number) => {
                  if (idx >= 0 && idx < this.vm.sortOptions.length) {
                    this.vm.selectSort(this.vm.sortOptions[idx].key);
                  }
                }
              })
            }
            .width('100%')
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
  private buildSearchFooter() {
    Column() {
      if (this.vm.hasSearched && this.vm.results.length > 0 && this.vm.hasMore) {
        if (this.vm.isLoadingMore) {
          Row({ space: 8 }) {
            LoadingProgress()
              .width(20)
              .height(20)
              .color(this.session.accentColor())
            Text('加载更多结果…')
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
          }
          .padding({ top: 12, bottom: 16 })
        } else {
          Button('加载更多结果', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .height(38)
            .fontSize(13)
            .padding({ left: 22, right: 22 })
            .margin({ top: 10, bottom: 16 })
            .onClick(() => {
              this.vm.submitSearch(false);
            })
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  private buildTypeFilterBar() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        BgmNativeChipBar({
          labels: this.optionLabels(this.vm.typeOptions),
          selectedIndex: this.selectedTypeIndex(),
          inTitleBar: true,
          verticalPadding: 6,
          onSelectIndex: (idx: number) => {
            if (idx >= 0 && idx < this.vm.typeOptions.length) {
              this.vm.selectType(this.vm.typeOptions[idx].code);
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
      List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
        ListItemGroup({
          header: this.buildSearchHeader(),
          footer: this.buildSearchFooter(),
          space: this.session.settings.listSpace()
        }) {
          if (!this.vm.hasSearched) {
            ListItem() {
              Column() {
                Column({ space: 18 }) {
                  Column({ space: 8 }) {
                    Text('排序方式')
                      .fontSize(13)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_secondary'))
                      .width('100%')
                    BgmNativeSegmentControl({
                      labels: this.optionLabels(this.vm.sortOptions),
                      selectedIndex: this.selectedSortIndex(),
                      onSelectIndex: (idx: number) => {
                        if (idx >= 0 && idx < this.vm.sortOptions.length) {
                          this.vm.selectSort(this.vm.sortOptions[idx].key);
                        }
                      }
                    })
                  }
                  .width('100%')

                  if (this.vm.history.length > 0) {
                    Column({ space: 10 }) {
                      Row() {
                        Text('最近搜索')
                          .fontSize(14)
                          .fontWeight(FontWeight.Bold)
                          .fontColor($r('app.color.text_primary'))
                        Blank()
                        Button('清空', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.TEXTUAL })
                          .height(28)
                          .fontSize(12)
                          .fontColor($r('app.color.text_tertiary'))
                          .onClick(() => {
                            this.vm.clearHistory();
                          })
                      }
                      .width('100%')

                      Flex({ wrap: FlexWrap.Wrap }) {
                        ForEach(this.vm.history, (term: string) => {
                          Button(term, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                            .height(32)
                            .fontSize(13)
                            .margin({ right: 8, bottom: 8 })
                            .onClick(() => {
                              this.vm.searchByPreset(term);
                            })
                        }, (term: string) => `hist_${term}`)
                      }
                      .width('100%')
                    }
                    .width('100%')
                  }

                  Column({ space: 10 }) {
                    Text('热门条目检索')
                      .fontSize(14)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                      .width('100%')

                    Flex({ wrap: FlexWrap.Wrap }) {
                      ForEach(this.vm.hotSuggestions, (word: string) => {
                        Button(word, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                          .height(32)
                          .fontSize(13)
                          .fontColor(this.session.accentStrongColor())
                          .backgroundColor(this.session.accentSoftColor())
                          .margin({ right: 8, bottom: 8 })
                          .onClick(() => {
                            this.vm.searchByPreset(word);
                          })
                      }, (word: string) => `hot_${word}`)
                    }
                    .width('100%')
                  }
                  .width('100%')
                }
                .width('100%')
                .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_READ })
                .padding({ top: 2 })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }
          } else if (this.vm.isSearching && this.vm.results.length === 0) {
            ListItem() {
              BgmLoadingView({ message: '正在检索 Bangumi 条目库…' })
            }
          } else if (this.vm.errorMessage.length > 0 && this.vm.results.length === 0) {
            ListItem() {
              BgmErrorView({
                message: this.vm.errorMessage,
                onRetry: () => {
                  this.vm.submitSearch(true);
                }
              })
            }
          } else if (this.vm.results.length === 0) {
            ListItem() {
              BgmEmptyView({
                title: '未找到相关条目',
                subtitle: '可以尝试更短的关键词，或切换条目标签类型'
              })
            }
          } else {
            ForEach(this.vm.results, (item: SubjectItem) => {
              ListItem() {
                SubjectRankRow({
                  subject: item,
                  cardIdPrefix: 'search',
                  onTapSubject: (s: SubjectItem, cardId: string) => {
                    this.openSubject(s, cardId);
                  }
                })
              }
            }, (item: SubjectItem) => `sr_${item.id}`)
          }
        }
      }
      .lanes(this.useTwoLanes() ? 2 : 1, 12)
      .width('100%')
      .height('100%')
      .padding({ left: this.leftGridPadding(), right: this.rightGridPadding() })
      .clip(false)
      .cachedCount(3, true)
      .contentEndOffset(DesignTokens.pageContentEndOffset(this.session.bottomAvoidHeight))
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .onReachEnd(() => {
        if (this.vm.hasSearched) {
          this.vm.submitSearch(false);
        }
      })
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: false,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: '搜索'
        },
        bottomBuilder: {
          builder: (): void => this.buildTypeFilterBar(),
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
    })
  }
}
