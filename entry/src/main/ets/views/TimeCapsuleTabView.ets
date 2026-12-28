import { DesignTokens } from '../common/DesignTokens';
import { SubjectItem, TimelineEventItem } from '../model/BangumiModels';
import { ScrollHideDetector } from '../utils/ImmersiveHelper';
import { TimeFormatHelper } from '../utils/TimeFormatHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { TimeCapsuleViewModel } from '../viewmodel/TimeCapsuleViewModel';
import { BgmEmptyView, BgmErrorView, BgmImmersiveRefresh, BgmLoadingView } from './components/CommonComponents';
import { BgmNetworkImage } from './components/BgmNetworkImage';

@ComponentV2
export struct TimeCapsuleTabView {
  @Param vm: TimeCapsuleViewModel = new TimeCapsuleViewModel();
  @Param scroller: Scroller = new Scroller();
  @Param topContentOffset: number = 128;
  @Event onOpenSubject: (subject: SubjectItem, cardId: string) => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  private scrollDetector: ScrollHideDetector = new ScrollHideDetector();

  aboutToAppear(): void {
    this.vm.ensureLoaded();
  }

  private openSubjectById(subjectId: number, title: string, cover: string, cardId: string): void {
    if (subjectId <= 0) {
      return;
    }
    const stub: SubjectItem = new SubjectItem();
    stub.id = subjectId;
    stub.nameCn = title;
    stub.coverUrl = cover;
    this.onOpenSubject(stub, cardId);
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

        if (evt.subjectId > 0) {
          Row({ space: 10 }) {
            if (evt.subjectCover.length > 0) {
              BgmNetworkImage({
                imgUrl: evt.subjectCover,
                imgWidth: 42,
                imgHeight: 58,
                imgRadius: DesignTokens.RADIUS_XS,
                fallbackIcon: $r('sys.symbol.picture'),
                fallbackIconSize: 16
              })
            }
            Column({ space: 3 }) {
              Text(evt.subjectTitle.length > 0 ? evt.subjectTitle : `条目 #${evt.subjectId}`)
                .fontSize(this.session.settings.scaledFont(13))
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text('点击查看条目详情')
                .fontSize(11)
                .fontColor(this.session.accentStrongColor())
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(14)
              .fontColor([$r('app.color.text_tertiary')])
          }
          .width('100%')
          .padding(8)
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .id(`cap_sub_${evt.id}`)
          .onClick(() => {
            this.openSubjectById(evt.subjectId, evt.subjectTitle, evt.subjectCover, `cap_sub_${evt.id}`);
          })
        }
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

  build() {
    BgmImmersiveRefresh({
      refreshing: this.vm.isRefreshing,
      topOffset: this.topContentOffset,
      onRefresh: () => {
        this.vm.refresh();
      }
    }) {
      if (this.vm.isLoading && this.vm.events.length === 0) {
        Scroll(this.scroller) {
          BgmLoadingView({ message: '正在连接全站时间胶囊…' })
        }
        .padding({ top: this.topContentOffset + 8 })
        .clip(false)
        .width('100%')
        .height('100%')
      } else if (this.vm.errorMessage.length > 0 && this.vm.events.length === 0) {
        Scroll(this.scroller) {
          BgmErrorView({
            message: this.vm.errorMessage,
            onRetry: () => {
              this.vm.loadEvents(false);
            }
          })
        }
        .padding({ top: this.topContentOffset + 8 })
        .clip(false)
        .width('100%')
        .height('100%')
      } else if (this.vm.events.length === 0) {
        Scroll(this.scroller) {
          BgmEmptyView({
            title: '暂无全站动态',
            subtitle: '下拉刷新重新获取时间胶囊动态'
          })
        }
        .padding({ top: this.topContentOffset + 8 })
        .clip(false)
        .width('100%')
        .height('100%')
      } else {
        List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
          ListItem() {
            Column()
              .width('100%')
              .height(Math.max(0, this.topContentOffset + 8 - this.session.settings.listSpace()))
          }

          ForEach(this.vm.events, (evt: TimelineEventItem) => {
            ListItem() {
              this.buildEventRow(evt)
            }
            .padding({ left: DesignTokens.pageMargin(this.session.breakpoint), right: DesignTokens.pageMargin(this.session.breakpoint) })
          }, (evt: TimelineEventItem) => evt.id)
        }
        .width('100%')
        .height('100%')
        .constraintSize({ maxWidth: 920 })
        .clip(false)
        .cachedCount(3, true)
        .contentEndOffset(DesignTokens.tabContentEndOffset(this.session.bottomAvoidHeight))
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
}
