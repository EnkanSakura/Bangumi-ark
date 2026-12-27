import {
  BottomBuilderShowType,
  HdsNavDestination,
  HdsNavDestinationTitleMode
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

  @Builder
  private buildTitleBottomSearchBar() {
    Column({ space: 6 }) {
      Search({ value: this.vm.keyword, placeholder: '输入番剧、书籍、游戏名称…' })
        .width('100%')
        .height(40)
        .searchButton('搜索', {
          fontSize: 13,
          fontColor: this.session.accentStrongColor()
        })
        .caretStyle({ color: this.session.accentColor() })
        .cancelButton({ style: CancelButtonStyle.INPUT })
        .margin({ left: DesignTokens.SPACE_LG, right: DesignTokens.SPACE_LG })
        .onChange((val: string) => {
          this.vm.updateKeyword(val);
        })
        .onSubmit((val: string) => {
          this.vm.updateKeyword(val);
          this.vm.submitSearch(true);
        })

      BgmNativeChipBar({
        labels: this.optionLabels(this.vm.typeOptions),
        selectedIndex: this.selectedTypeIndex(),
        inTitleBar: true,
        verticalPadding: 2,
        onSelectIndex: (idx: number) => {
          if (idx >= 0 && idx < this.vm.typeOptions.length) {
            this.vm.selectType(this.vm.typeOptions[idx].code);
          }
        }
      })
    }
    .width('100%')
  }

  build() {
    HdsNavDestination() {
      Column() {
        if (!this.vm.hasSearched) {
          Scroll(this.scroller) {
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
            .padding({
              top: 10,
              left: DesignTokens.SPACE_LG,
              right: DesignTokens.SPACE_LG,
              bottom: this.session.bottomAvoidHeight + 24
            })
          }
          .clip(false)
          .width('100%')
          .height('100%')
        } else if (this.vm.isSearching && this.vm.results.length === 0) {
          Scroll(this.scroller) {
            BgmLoadingView({ message: '正在检索 Bangumi 条目库…' })
          }
          .clip(false)
          .width('100%')
          .height('100%')
        } else if (this.vm.errorMessage.length > 0 && this.vm.results.length === 0) {
          Scroll(this.scroller) {
            BgmErrorView({
              message: this.vm.errorMessage,
              onRetry: () => {
                this.vm.submitSearch(true);
              }
            })
          }
          .clip(false)
          .width('100%')
          .height('100%')
        } else if (this.vm.results.length === 0) {
          Scroll(this.scroller) {
            BgmEmptyView({
              title: '未找到相关条目',
              subtitle: '可以尝试更短的关键词，或切换条目标签类型'
            })
          }
          .clip(false)
          .width('100%')
          .height('100%')
        } else {
          List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
            ListItem() {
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
              .padding({ bottom: 4 })
            }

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

            if (this.vm.hasMore) {
              ListItem() {
                Column() {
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
                      .margin({ top: 8, bottom: 16 })
                      .onClick(() => {
                        this.vm.submitSearch(false);
                      })
                  }
                }
                .width('100%')
                .alignItems(HorizontalAlign.Center)
              }
            }
          }
          .width('100%')
          .height('100%')
          .clip(false)
          .cachedCount(3, true)
          .padding({ left: DesignTokens.SPACE_LG, right: DesignTokens.SPACE_LG })
          .contentStartOffset(8)
          .contentEndOffset(this.session.bottomAvoidHeight + 24)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
          .onReachEnd(() => {
            this.vm.submitSearch(false);
          })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_canvas'))
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: true,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: '搜索'
        },
        bottomBuilder: {
          builder: (): void => this.buildTitleBottomSearchBar(),
          height: 86,
          showType: BottomBuilderShowType.DIRECTLY_SHOW
        }
      }
    })
    .bindToScrollable([this.scroller])
    .withTheme({ enableThemeColorMode: true })
    .backgroundColor($r('app.color.bg_canvas'))
    .onReady((ctx: NavDestinationContext) => {
      this.navPathStack = ctx.pathStack;
    })
  }
}
