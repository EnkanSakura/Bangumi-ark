import { SubjectTypeCode } from '../../common/Constants';
import { DesignTokens } from '../../common/DesignTokens';
import { SubjectItem } from '../../model/BangumiModels';
import { AppSessionStore } from '../../viewmodel/AppSessionStore';
import { BgmScoreBadge } from './CommonComponents';
import { BgmNetworkImage } from './BgmNetworkImage';

@ComponentV2
export struct SubjectPosterCard {
  @Param subject: SubjectItem = new SubjectItem();
  @Param cardIdPrefix: string = 'cal';
  @Event onTapSubject: (subject: SubjectItem, cardId: string) => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();

  private resolvedCardId(): string {
    return `${this.cardIdPrefix}_${this.subject.id}`;
  }

  build() {
    Column({ space: 6 }) {
      Stack({ alignContent: Alignment.TopEnd }) {
        BgmNetworkImage({
          imgUrl: this.subject.coverUrl,
          imgWidth: DesignTokens.COVER_CARD_W,
          imgHeight: DesignTokens.COVER_CARD_H,
          imgRadius: DesignTokens.RADIUS_SM,
          fallbackIcon: $r('sys.symbol.picture'),
          fallbackIconSize: 26
        })

        if (this.subject.score > 0) {
          Row({ space: 2 }) {
            SymbolGlyph($r('sys.symbol.star_fill'))
              .fontSize(10)
              .fontColor([$r('app.color.bgm_star')])
            Text(this.subject.score.toFixed(1))
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
          }
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .margin({ top: 6, right: 6 })
          .borderRadius(DesignTokens.RADIUS_XS)
          .backgroundColor('#B318191C')
        }
      }

      Text(this.subject.displayTitle(this.session.settings.titleLanguage))
        .fontSize(this.session.settings.scaledFont(13))
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .lineHeight(18)
        .width(DesignTokens.COVER_CARD_W)

      if (this.subject.doingCount > 0) {
        Text(`${this.subject.doingCount} 人在看`)
          .fontSize(11)
          .fontColor($r('app.color.text_tertiary'))
          .maxLines(1)
          .width(DesignTokens.COVER_CARD_W)
      } else if (this.subject.airDate.length > 0) {
        Text(this.subject.airDate)
          .fontSize(11)
          .fontColor($r('app.color.text_tertiary'))
          .maxLines(1)
          .width(DesignTokens.COVER_CARD_W)
      }
    }
    .width(DesignTokens.COVER_CARD_W)
    .alignItems(HorizontalAlign.Start)
    .id(this.resolvedCardId())
    .onClick(() => {
      this.onTapSubject(this.subject, this.resolvedCardId());
    })
  }
}

@ComponentV2
export struct SubjectRankRow {
  @Param subject: SubjectItem = new SubjectItem();
  @Param displayOrder: number = 0;
  @Param cardIdPrefix: string = 'rank';
  @Event onTapSubject: (subject: SubjectItem, cardId: string) => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();

  private resolvedCardId(): string {
    return `${this.cardIdPrefix}_${this.subject.id}`;
  }

  build() {
    Row({ space: 12 }) {
      Stack({ alignContent: Alignment.TopStart }) {
        BgmNetworkImage({
          imgUrl: this.subject.coverUrl,
          imgWidth: DesignTokens.COVER_ROW_W,
          imgHeight: DesignTokens.COVER_ROW_H,
          imgRadius: DesignTokens.RADIUS_SM,
          fallbackIcon: $r('sys.symbol.picture'),
          fallbackIconSize: 22
        })

        if (this.displayOrder > 0 && this.displayOrder <= 3) {
          Text(`${this.displayOrder}`)
            .fontSize(11)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .backgroundColor(this.displayOrder === 1 ? this.session.accentColor() : $r('app.color.bgm_star'))
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius({ topLeft: DesignTokens.RADIUS_SM, bottomRight: DesignTokens.RADIUS_XS })
        }
      }

      Column({ space: 5 }) {
        Text(this.subject.displayTitle(this.session.settings.titleLanguage))
          .fontSize(this.session.settings.scaledFont(15))
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .lineHeight(20)

        if (this.subject.subTitle(this.session.settings.titleLanguage).length > 0) {
          Text(this.subject.subTitle(this.session.settings.titleLanguage))
            .fontSize(this.session.settings.scaledFont(12))
            .fontColor($r('app.color.text_tertiary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }

        Row({ space: 6 }) {
          Text(SubjectTypeCode.label(this.subject.subjectType))
            .fontSize(11)
            .fontColor($r('app.color.text_secondary'))
            .backgroundColor($r('app.color.bg_surface_muted'))
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(4)

          if (this.subject.airDate.length > 0) {
            Text(this.subject.airDate)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
          }

          if (this.subject.totalEpisodes > 0) {
            Text(`${this.subject.totalEpisodes} 话`)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
          }
        }
        .alignItems(VerticalAlign.Center)

        Row() {
          BgmScoreBadge({
            score: this.subject.score,
            rank: this.subject.rank,
            compact: true
          })
          Blank()
          if (this.subject.ratingTotal > 0) {
            Text(`${this.subject.ratingTotal} 人评分`)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
          }
        }
        .width('100%')
        .margin({ top: 2 })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .justifyContent(FlexAlign.SpaceBetween)
      .constraintSize({ minHeight: DesignTokens.COVER_ROW_H })
    }
    .width('100%')
    .padding(this.session.settings.cardPadding())
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
    .id(this.resolvedCardId())
    .onClick(() => {
      this.onTapSubject(this.subject, this.resolvedCardId());
    })
  }
}