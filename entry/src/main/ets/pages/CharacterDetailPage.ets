import { HdsNavDestination, HdsNavDestinationTitleMode } from '@kit.UIDesignKit';
import { RouteNames } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import {
  CharacterDetailRouteParam,
  CharacterSubjectWork,
  CharacterVoiceActor,
  InfoboxRow,
  PersonDetailRouteParam,
  SubjectDetailRouteParam
} from '../model/BangumiModels';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { CharacterDetailViewModel } from '../viewmodel/CharacterDetailViewModel';
import { BgmSectionLoading } from '../views/components/CommonComponents';
import { BgmNetworkImage } from '../views/components/BgmNetworkImage';
import { ImageViewer, ImageViewerItem } from '../views/components/ImageViewer';
import { HtmlParser } from '../utils/HtmlParser';

@Builder
export function CharacterDetailPageBuilder() {
  CharacterDetailPage()
}

@ComponentV2
struct CharacterDetailPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();
  private vm: CharacterDetailViewModel = new CharacterDetailViewModel();

  @Local characterId: number = 0;
  @Local nameHint: string = '';
  @Local avatarHint: string = '';
  @Local showHdViewer: boolean = false;

  @Builder
  private buildHdViewerModal() {
    ImageViewer({
      images: [this.buildAvatarViewerItem()],
      initialIndex: 0,
      onClose: () => {
        this.showHdViewer = false;
      }
    })
  }

  private buildAvatarViewerItem(): ImageViewerItem {
    const item: ImageViewerItem = {
      previewUrl: this.vm.detail.avatarUrl,
      originalUrl: this.vm.detail.avatarLargeUrl.length > 0
        ? this.vm.detail.avatarLargeUrl
        : HtmlParser.toLargeImageUrl(this.vm.detail.avatarUrl),
      title: this.vm.detail.name.length > 0 ? this.vm.detail.name : this.nameHint
    };
    return item;
  }

  private openSubject(work: CharacterSubjectWork): void {
    const param: SubjectDetailRouteParam = {
      subjectId: work.subjectId,
      titleHint: work.displayTitle(this.session.settings.titleLanguage),
      coverHint: work.coverUrl
    };
    this.navPathStack.pushPathByName(RouteNames.SUBJECT_DETAIL, param);
  }

  private openPerson(va: CharacterVoiceActor): void {
    const param: PersonDetailRouteParam = {
      personId: va.personId,
      nameHint: va.name,
      avatarHint: va.avatarUrl
    };
    this.navPathStack.pushPathByName(RouteNames.PERSON_DETAIL, param);
  }

  private baseReaderSidePadding(): number {
    const margin: number = DesignTokens.pageMargin(this.session.contentBreakpoint);
    const avail: number = this.session.contentWidthVp;
    if (avail > DesignTokens.CONTENT_MAX_WIDTH_READ + margin * 2) {
      return Math.floor((avail - DesignTokens.CONTENT_MAX_WIDTH_READ) / 2);
    }
    return margin;
  }

  private leftReaderPadding(): number {
    return Math.max(this.baseReaderSidePadding(), this.session.leftAvoidWidth);
  }

  private rightReaderPadding(): number {
    return Math.max(this.baseReaderSidePadding(), this.session.rightAvoidWidth);
  }

  @Builder
  private buildHeroCard() {
    Row({ space: 14 }) {
      Stack() {
        BgmNetworkImage({
          imgUrl: this.vm.detail.avatarUrl,
          imgWidth: 102,
          imgHeight: 136,
          imgRadius: DesignTokens.RADIUS_SM,
          fallbackIcon: $r('sys.symbol.person_fill'),
          fallbackIconSize: 28
        })
      }
      .onClick(() => {
        if (this.vm.detail.avatarUrl.length > 0 || this.vm.detail.avatarLargeUrl.length > 0) {
          this.showHdViewer = true;
        }
      })

      Column({ space: 8 }) {
        Text(this.vm.detail.name.length > 0 ? this.vm.detail.name : this.nameHint)
          .fontSize(19)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Flex({ wrap: FlexWrap.Wrap }) {
          Text('虚拟角色')
            .fontSize(11)
            .fontColor(this.session.accentStrongColor())
            .backgroundColor(this.session.accentSoftColor())
            .padding({ left: 7, right: 7, top: 2, bottom: 2 })
            .borderRadius(4)
            .margin({ right: 6, bottom: 4 })

          if (this.vm.detail.gender.length > 0) {
            Text(this.vm.detail.gender)
              .fontSize(11)
              .fontColor($r('app.color.text_secondary'))
              .backgroundColor($r('app.color.bg_surface_muted'))
              .padding({ left: 7, right: 7, top: 2, bottom: 2 })
              .borderRadius(4)
              .margin({ right: 6, bottom: 4 })
          }

          if (this.vm.detail.birthdayText.length > 0) {
            Text(`生日 ${this.vm.detail.birthdayText}`)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .margin({ bottom: 4 })
          }
        }
        .width('100%')

        Row({ space: 14 }) {
          Text(`收藏 ${this.vm.detail.collectsCount}`)
            .fontSize(12)
            .fontColor($r('app.color.bgm_blue'))
          Text(`吐槽 ${this.vm.detail.commentsCount}`)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  private buildSummaryCard() {
    Column({ space: 6 }) {
      Text('角色简介')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      if (this.vm.isLoadingDetail && this.vm.detail.summary.length === 0) {
        BgmSectionLoading({ message: '加载角色简介…', minHeight: 56 })
      } else if (this.vm.detail.summary.length === 0) {
        Text('暂无角色简介')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
      } else {
        Text(this.vm.detail.summary)
          .fontSize(14)
          .fontColor($r('app.color.text_secondary'))
          .lineHeight(22)
          .maxLines(this.vm.summaryExpanded ? 40 : 5)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Button(this.vm.summaryExpanded ? '收起简介' : '展开全部', {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.TEXTUAL
        })
          .height(28)
          .fontSize(12)
          .padding({ left: 0, right: 8 })
          .onClick(() => {
            this.vm.toggleSummary();
          })
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private buildInfoboxCard() {
    Column({ space: 8 }) {
      Text('角色档案')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')

      if (this.vm.isLoadingDetail && this.vm.detail.infobox.length === 0) {
        BgmSectionLoading({ message: '加载角色档案…', minHeight: 56 })
      } else if (this.vm.detail.infobox.length === 0) {
        Text('暂无档案信息')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .width('100%')
      } else {
        ForEach(this.vm.detail.infobox, (row: InfoboxRow, idx: number) => {
          Column({ space: 6 }) {
            if (idx > 0) {
              Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))
            }
            Row({ space: 10 }) {
              Text(row.key)
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
                .width(78)
              Text(row.value)
                .fontSize(13)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
                .lineHeight(19)
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)
          }
        }, (row: InfoboxRow, idx: number) => `cinfo_${idx}_${row.key}`)
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
  }

  @Builder
  private buildVoiceActorsCard() {
    Column({ space: 10 }) {
      Text('配音演员 (CV)')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')

      if (this.vm.isLoadingVoiceActors && this.vm.voiceActors.length === 0) {
        BgmSectionLoading({ message: '加载配音演员…', minHeight: 56 })
      } else if (this.vm.voiceActors.length === 0) {
        Text('暂无配音演员信息')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .width('100%')
      } else {
        ForEach(this.vm.voiceActors, (va: CharacterVoiceActor) => {
          Row({ space: 10 }) {
            BgmNetworkImage({
              imgUrl: va.avatarUrl,
              imgWidth: 40,
              imgHeight: 40,
              imgRadius: 20,
              fallbackIcon: $r('sys.symbol.person_fill'),
              fallbackIconSize: 16
            })
            Column({ space: 2 }) {
              Text(va.name)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text(va.subjectTitle.length > 0 ? `${va.roleText} · ${va.subjectTitle}` : va.roleText)
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(14)
              .fontColor([$r('app.color.text_tertiary')])
          }
          .width('100%')
          .padding(10)
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .onClick(() => {
            this.openPerson(va);
          })
        }, (va: CharacterVoiceActor) => `va_${va.personId}_${va.subjectId}`)
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
  }

  @Builder
  private buildWorksCard() {
    Column({ space: 10 }) {
      Text(this.vm.subjects.length > 0 ? `出演作品 (${this.vm.subjects.length})` : '出演作品')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')

      if (this.vm.isLoadingSubjects && this.vm.subjects.length === 0) {
        BgmSectionLoading({ message: '加载出演作品…', minHeight: 112 })
      } else if (this.vm.subjects.length === 0) {
        Text('暂无出演作品')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .width('100%')
      } else {
        List({ space: 10 }) {
          ForEach(this.vm.subjects, (work: CharacterSubjectWork) => {
            ListItem() {
              Column({ space: 5 }) {
                BgmNetworkImage({
                  imgUrl: work.coverUrl,
                  imgWidth: 88,
                  imgHeight: 122,
                  imgRadius: DesignTokens.RADIUS_SM,
                  fallbackIcon: $r('sys.symbol.picture'),
                  fallbackIconSize: 20
                })
                if (work.staffRole.length > 0) {
                  Text(work.staffRole)
                    .fontSize(10)
                    .fontColor(this.session.accentStrongColor())
                    .maxLines(1)
                }
                Text(work.displayTitle(this.session.settings.titleLanguage))
                  .fontSize(12)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width(88)
              }
              .width(88)
              .alignItems(HorizontalAlign.Start)
              .onClick(() => {
                this.openSubject(work);
              })
            }
          }, (work: CharacterSubjectWork) => `cw_${work.subjectId}`)
        }
        .listDirection(Axis.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
        .height(178)
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
  }

  build() {
    HdsNavDestination() {
      Column() {
        List({ space: 12, scroller: this.scroller }) {
          ListItem() {
            this.buildHeroCard()
          }
          ListItem() {
            this.buildSummaryCard()
          }
          ListItem() {
            this.buildVoiceActorsCard()
          }
          ListItem() {
            this.buildWorksCard()
          }
          ListItem() {
            this.buildInfoboxCard()
          }
        }
        .width('100%')
        .height('100%')
        .clip(false)
        .cachedCount(3, true)
        .padding({ left: this.leftReaderPadding(), right: this.rightReaderPadding() })
        .contentStartOffset(8)
        .contentEndOffset(DesignTokens.pageContentEndOffset(this.session.bottomAvoidHeight))
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Center)
      .backgroundColor($r('app.color.bg_canvas'))
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: true,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: this.vm.detail.name.length > 0 ? this.vm.detail.name : (this.nameHint.length > 0 ? this.nameHint : '角色详情')
        }
      }
    })
    .bindToScrollable([this.scroller])
    .bindContentCover($$this.showHdViewer, this.buildHdViewerModal(), {
      modalTransition: ModalTransition.ALPHA
    })
    .withTheme({ enableThemeColorMode: true })
    .backgroundColor($r('app.color.bg_canvas'))
    .onReady((ctx: NavDestinationContext) => {
      this.navPathStack = ctx.pathStack;
      const param: CharacterDetailRouteParam | undefined = ctx.pathInfo.param as CharacterDetailRouteParam | undefined;
      if (param !== undefined && param.characterId > 0) {
        this.characterId = param.characterId;
        this.nameHint = param.nameHint;
        this.avatarHint = param.avatarHint;
        this.vm.load(param.characterId, param.nameHint, param.avatarHint);
      }
    })
  }
}
