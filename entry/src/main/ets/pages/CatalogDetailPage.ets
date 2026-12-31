import { HdsNavDestination, HdsNavDestinationTitleMode, HideMode } from '@kit.UIDesignKit';
import { RouteNames } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import {
  CatalogDetailData,
  CatalogDetailRouteParam,
  SubjectDetailRouteParam,
  SubjectItem
} from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { LongTakeTransitionManager } from '../utils/LongTakeTransition';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { BgmNetworkImage } from '../views/components/BgmNetworkImage';
import {
  BgmEmptyView,
  BgmErrorView,
  BgmSectionLoading
} from '../views/components/CommonComponents';

@Builder
export function CatalogDetailPageBuilder() {
  CatalogDetailPage()
}

@ComponentV2
struct CatalogDetailPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();

  @Local catalogId: string = '';
  @Local titleHint: string = '目录详情';
  @Local detail: CatalogDetailData = new CatalogDetailData();
  @Local isLoading: boolean = false;
  @Local errorMessage: string = '';

  private async loadData(id: string): Promise<void> {
    this.catalogId = id;
    const cached: CatalogDetailData | null = await BangumiRepository.loadCachedJsonAsync<CatalogDetailData>(`cat_detail_${id}`);
    if (cached !== null && (cached.title.length > 0 || cached.subjects.length > 0)) {
      this.detail = cached;
    } else {
      this.isLoading = true;
    }
    this.errorMessage = '';
    const res: RepoResponse<CatalogDetailData | null> = await BangumiRepository.fetchCatalogDetail(id);
    if (res.ok && res.data !== null) {
      this.detail = res.data;
    } else if (this.detail.subjects.length === 0 && this.detail.title.length === 0) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
  }

  private openSubject(s: SubjectItem, cardId: string): void {
    if (s.id <= 0) {
      return;
    }
    if (cardId.length > 0) {
      LongTakeTransitionManager.getInstance().captureCardRect(this.getUIContext(), cardId, DesignTokens.RADIUS_SM);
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
    return ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, false);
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

  @Builder
  private buildCatalogHeader() {
    Column() {
      Column()
        .width('100%')
        .height(this.topBarHeight() + 4)

      if (this.detail.description.length > 0 || this.detail.creatorName.length > 0 || (this.isLoading && this.detail.title.length === 0)) {
        Column() {
          Column({ space: 8 }) {
            if (this.detail.creatorName.length > 0) {
              Row({ space: 10 }) {
                BgmNetworkImage({
                  imgUrl: this.detail.creatorAvatar,
                  imgWidth: 32,
                  imgHeight: 32,
                  imgRadius: 16,
                  fallbackIcon: $r('sys.symbol.person_fill'),
                  fallbackIconSize: 16
                })
                Text(`整理者：${this.detail.creatorName}`)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.session.accentStrongColor())
              }
            }
            if (this.detail.description.length > 0) {
              Text(this.detail.description)
                .fontSize(13)
                .fontColor($r('app.color.text_secondary'))
                .lineHeight(20)
            } else if (this.isLoading) {
              BgmSectionLoading({ message: '加载目录简介…', minHeight: 40 })
            }
          }
          .width('100%')
          .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_SETTINGS })
          .padding(14)
          .backgroundColor($r('app.color.bg_surface'))
          .borderRadius(DesignTokens.RADIUS_MD)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding({ bottom: this.session.settings.listSpace() })
      }
    }
    .width('100%')
  }

  build() {
    HdsNavDestination() {
      List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
        ListItemGroup({ header: this.buildCatalogHeader(), space: this.session.settings.listSpace() }) {
          if (this.isLoading && this.detail.subjects.length === 0) {
            ListItem() {
              BgmSectionLoading({ message: '加载目录条目清单…', minHeight: 120 })
            }
          } else if (this.errorMessage.length > 0 && this.detail.subjects.length === 0) {
            ListItem() {
              BgmErrorView({
                message: this.errorMessage,
                onRetry: () => {
                  this.loadData(this.catalogId);
                }
              })
            }
          } else if (this.detail.subjects.length === 0) {
            ListItem() {
              BgmEmptyView({ title: '目录暂无公开条目', subtitle: '部分目录可能需要登录网页 Cookie 才能浏览' })
            }
          } else {
            ForEach(this.detail.subjects, (item: SubjectItem) => {
              ListItem() {
                Row({ space: 12 }) {
                  BgmNetworkImage({
                    imgUrl: item.coverUrl,
                    imgWidth: 56,
                    imgHeight: 78,
                    imgRadius: DesignTokens.RADIUS_XS,
                    fallbackIcon: $r('sys.symbol.picture'),
                    fallbackIconSize: 18
                  })
                  Column({ space: 5 }) {
                    Text(item.nameCn.length > 0 ? item.nameCn : item.name)
                      .fontSize(this.session.settings.scaledFont(14))
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_primary'))
                      .maxLines(2)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    if (item.name.length > 0 && item.nameCn.length > 0 && item.name !== item.nameCn) {
                      Text(item.name)
                        .fontSize(12)
                        .fontColor($r('app.color.text_tertiary'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                    if (item.summary.length > 0) {
                      Text(item.summary)
                        .fontSize(12)
                        .fontColor($r('app.color.text_secondary'))
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .lineHeight(17)
                    }
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                }
                .width('100%')
                .padding(this.session.settings.cardPadding())
                .backgroundColor($r('app.color.bg_surface'))
                .borderRadius(DesignTokens.RADIUS_MD)
                .id(`catd_${item.id}`)
                .onClick(() => {
                  this.openSubject(item, `catd_${item.id}`);
                })
              }
            }, (item: SubjectItem) => `catd_${item.id}`)
          }
        }
      }
      .lanes(this.detail.subjects.length > 0 && this.session.isContentWide() ? 2 : 1, 12)
      .width('100%')
      .height('100%')
      .clip(false)
      .padding({ left: this.leftGridPadding(), right: this.rightGridPadding() })
      .contentEndOffset(DesignTokens.pageContentEndOffset(this.session.bottomAvoidHeight))
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: false,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: this.detail.title.length > 0 ? this.detail.title : this.titleHint,
          subTitle: this.detail.totalCount > 0 ? `共 ${this.detail.totalCount} 条目` : '目录条目清单'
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
    .bindToScrollable([this.scroller])
    .withTheme({ enableThemeColorMode: true })
    .backgroundColor($r('app.color.bg_canvas'))
    .onReady((ctx: NavDestinationContext) => {
      this.navPathStack = ctx.pathStack;
      const p: CatalogDetailRouteParam | null | undefined = ctx.pathInfo.param as CatalogDetailRouteParam | null | undefined;
      if (p !== null && p !== undefined && p.catalogId.length > 0) {
        this.titleHint = p.titleHint;
        this.loadData(p.catalogId);
      }
    })
  }
}
