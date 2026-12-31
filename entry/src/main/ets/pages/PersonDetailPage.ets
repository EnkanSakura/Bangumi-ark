import { HdsNavDestination, HdsNavDestinationTitleMode } from '@kit.UIDesignKit';
import { RouteNames } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import {
  CharacterDetailRouteParam,
  InfoboxRow,
  PersonDetailRouteParam,
  PersonSubjectWork,
  PersonVoicedCharacter,
  SubjectDetailRouteParam
} from '../model/BangumiModels';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { PersonDetailViewModel } from '../viewmodel/PersonDetailViewModel';
import { BgmSectionLoading } from '../views/components/CommonComponents';
import { BgmNetworkImage } from '../views/components/BgmNetworkImage';
import { ImageViewer, ImageViewerItem } from '../views/components/ImageViewer';
import { HtmlParser } from '../utils/HtmlParser';

@Builder
export function PersonDetailPageBuilder() {
  PersonDetailPage()
}

@ComponentV2
struct PersonDetailPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();
  private vm: PersonDetailViewModel = new PersonDetailViewModel();

  @Local personId: number = 0;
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

  private careerLabel(code: string): string {
    if (code === 'seiyu') {
      return '声优';
    }
    if (code === 'producer') {
      return '制作人 / 公司';
    }
    if (code === 'mangaka') {
      return '漫画家';
    }
    if (code === 'artist') {
      return '音乐人';
    }
    if (code === 'illustrator') {
      return '插画师';
    }
    if (code === 'writer') {
      return '作家 / 脚本';
    }
    if (code === 'actor') {
      return '演员';
    }
    return code;
  }

  private openSubject(work: PersonSubjectWork): void {
    const param: SubjectDetailRouteParam = {
      subjectId: work.subjectId,
      titleHint: work.displayTitle(this.session.settings.titleLanguage),
      coverHint: work.coverUrl
    };
    this.navPathStack.pushPathByName(RouteNames.SUBJECT_DETAIL, param);
  }

  private openCharacter(ch: PersonVoicedCharacter): void {
    const param: CharacterDetailRouteParam = {
      characterId: ch.characterId,
      nameHint: ch.name,
      avatarHint: ch.avatarUrl
    };
    this.navPathStack.pushPathByName(RouteNames.CHARACTER_DETAIL, param);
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
          imgWidth: 100,
          imgHeight: 132,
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

        if (this.vm.detail.careers.length > 0) {
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.vm.detail.careers, (c: string) => {
              Text(this.careerLabel(c))
                .fontSize(11)
                .fontColor($r('app.color.bgm_blue'))
                .backgroundColor($r('app.color.bgm_blue_soft'))
                .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                .borderRadius(4)
                .margin({ right: 6, bottom: 4 })
            }, (c: string) => `car_${c}`)
          }
          .width('100%')
        }

        if (this.vm.detail.birthdayText.length > 0) {
          Text(`出生：${this.vm.detail.birthdayText}`)
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
        }

        Row({ space: 14 }) {
          Text(`收藏 ${this.vm.detail.collectsCount}`)
            .fontSize(12)
            .fontColor(this.session.accentStrongColor())
          Text(`评论 ${this.vm.detail.commentsCount}`)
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
      Text('人物简介')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      if (this.vm.isLoadingDetail && this.vm.detail.summary.length === 0) {
        BgmSectionLoading({ message: '加载人物简介…', minHeight: 56 })
      } else if (this.vm.detail.summary.length === 0) {
        Text('暂无人物简介')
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
  private buildCharactersCard() {
    Column({ space: 10 }) {
      Text(this.vm.characters.length > 0 ? `配音角色 (${this.vm.characters.length})` : '配音角色')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')

      if (this.vm.isLoadingCharacters && this.vm.characters.length === 0) {
        BgmSectionLoading({ message: '加载配音角色…', minHeight: 84 })
      } else if (this.vm.characters.length === 0) {
        Text('暂无配音角色')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .width('100%')
      } else {
        List({ space: 10 }) {
          ForEach(this.vm.characters, (ch: PersonVoicedCharacter) => {
            ListItem() {
              Column({ space: 5 }) {
                BgmNetworkImage({
                  imgUrl: ch.avatarUrl,
                  imgWidth: 64,
                  imgHeight: 64,
                  imgRadius: 32,
                  fallbackIcon: $r('sys.symbol.person_fill'),
                  fallbackIconSize: 22
                })
                Text(ch.name)
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width(78)
                  .textAlign(TextAlign.Center)
                Text(ch.subjectTitle)
                  .fontSize(10)
                  .fontColor($r('app.color.text_tertiary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width(78)
                  .textAlign(TextAlign.Center)
              }
              .width(78)
              .alignItems(HorizontalAlign.Center)
              .onClick(() => {
                this.openCharacter(ch);
              })
            }
          }, (ch: PersonVoicedCharacter) => `pc_${ch.characterId}_${ch.subjectId}`)
        }
        .listDirection(Axis.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
        .height(110)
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
      Text(this.vm.subjects.length > 0 ? `参与作品 (${this.vm.subjects.length})` : '参与作品')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')

      if (this.vm.isLoadingSubjects && this.vm.subjects.length === 0) {
        BgmSectionLoading({ message: '加载参与作品…', minHeight: 84 })
      } else if (this.vm.subjects.length === 0) {
        Text('暂无参与作品')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .width('100%')
      } else {
        ForEach(this.vm.subjects, (work: PersonSubjectWork, idx: number) => {
        Column({ space: 8 }) {
          if (idx > 0) {
            Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))
          }
          Row({ space: 12 }) {
            BgmNetworkImage({
              imgUrl: work.coverUrl,
              imgWidth: 48,
              imgHeight: 66,
              imgRadius: DesignTokens.RADIUS_XS,
              fallbackIcon: $r('sys.symbol.picture'),
              fallbackIconSize: 16
            })
            Column({ space: 4 }) {
              Text(work.displayTitle(this.session.settings.titleLanguage))
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              if (work.staffRole.length > 0) {
                Text(work.staffRole)
                  .fontSize(11)
                  .fontColor($r('app.color.bgm_blue'))
                  .backgroundColor($r('app.color.bgm_blue_soft'))
                  .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                  .borderRadius(4)
              }
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(14)
              .fontColor([$r('app.color.text_tertiary')])
          }
          .width('100%')
          .onClick(() => {
            this.openSubject(work);
          })
        }
      }, (work: PersonSubjectWork) => `pw_${work.subjectId}_${work.staffRole}`)
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
  }

  @Builder
  private buildInfoboxCard() {
    Column({ space: 8 }) {
      Text('人物资料')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')

      if (this.vm.isLoadingDetail && this.vm.detail.infobox.length === 0) {
        BgmSectionLoading({ message: '加载人物资料…', minHeight: 56 })
      } else if (this.vm.detail.infobox.length === 0) {
        Text('暂无人物资料')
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
        }, (row: InfoboxRow, idx: number) => `pinfo_${idx}_${row.key}`)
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
            this.buildCharactersCard()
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
          mainTitle: this.vm.detail.name.length > 0 ? this.vm.detail.name : (this.nameHint.length > 0 ? this.nameHint : '人物 / Staff 详情')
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
      const param: PersonDetailRouteParam | undefined = ctx.pathInfo.param as PersonDetailRouteParam | undefined;
      if (param !== undefined && param.personId > 0) {
        this.personId = param.personId;
        this.nameHint = param.nameHint;
        this.avatarHint = param.avatarHint;
        this.vm.load(param.personId, param.nameHint, param.avatarHint);
      }
    })
  }
}
