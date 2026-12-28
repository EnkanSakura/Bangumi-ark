import { SubHeaderV2, SubHeaderV2Title } from '@kit.ArkUI';
import { CollectionTypeCode, FilterOption, SubjectTypeCode } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import { LocalTrackedRecord, SubjectItem, UserCollectionItem } from '../model/BangumiModels';
import { ScrollHideDetector } from '../utils/ImmersiveHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { TimelineViewModel } from '../viewmodel/TimelineViewModel';
import {
  BgmEmptyView,
  BgmErrorView,
  BgmImmersiveRefresh,
  BgmLoadingView,
  BgmNativeChipBar,
  BgmScoreBadge
} from './components/CommonComponents';
import { BgmNetworkImage } from './components/BgmNetworkImage';

@ComponentV2
export struct TimelineTabView {
  @Param vm: TimelineViewModel = new TimelineViewModel();
  @Param scroller: Scroller = new Scroller();
  @Param topContentOffset: number = 80;
  @Event onOpenSubject: (subject: SubjectItem, cardId: string) => void = () => {};
  @Event onOpenSettings: () => void = () => {};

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

  private optionLabels(options: FilterOption[]): string[] {
    const out: string[] = [];
    for (let i: number = 0; i < options.length; i++) {
      out.push(options[i].label);
    }
    return out;
  }

  private selectedIndexByCode(options: FilterOption[], code: number): number {
    for (let i: number = 0; i < options.length; i++) {
      if (options[i].code === code) {
        return i;
      }
    }
    return 0;
  }

  @Builder
  private buildProfileHeader() {
    Column({ space: 14 }) {
      Row({ space: 14 }) {
        if (this.session.isLoggedIn && this.session.currentUser.avatarUrl.length > 0) {
          BgmNetworkImage({
            imgUrl: this.session.currentUser.avatarUrl,
            imgWidth: 62,
            imgHeight: 62,
            imgRadius: 31,
            fallbackIcon: $r('sys.symbol.person_fill'),
            fallbackIconSize: 24
          })
        } else {
          Image($r('app.media.icon'))
            .width(62)
            .height(62)
            .borderRadius(18)
            .objectFit(ImageFit.Cover)
        }

        Column({ space: 4 }) {
          Text(this.session.isLoggedIn ? this.session.currentUser.displayName() : '我的 Bangumi 时光机')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          if (this.session.isLoggedIn) {
            Text(`@${this.session.currentUser.username} · UID ${this.session.currentUser.id}`)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
            if (this.session.currentUser.sign.length > 0) {
              Text(this.session.currentUser.sign)
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
          } else {
            Text(`本地已追 ${this.vm.localTrackedCount} 部 · 已点亮 ${this.vm.localWatchedEpCount} 话`)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')

      Button(this.session.isLoggedIn ? '账号与应用设置' : '前往设置绑定 Access Token', {
        type: ButtonType.Capsule,
        buttonStyle: this.session.isLoggedIn ? ButtonStyleMode.NORMAL : ButtonStyleMode.EMPHASIZED
      })
        .width('100%')
        .height(42)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .onClick(() => {
          this.onOpenSettings();
        })
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
  }

  @Builder
  private buildCollectionRow(col: UserCollectionItem) {
    Row({ space: 12 }) {
      BgmNetworkImage({
        imgUrl: col.coverUrl,
        imgWidth: 62,
        imgHeight: 86,
        imgRadius: DesignTokens.RADIUS_SM,
        fallbackIcon: $r('sys.symbol.picture'),
        fallbackIconSize: 20
      })

      Column({ space: 5 }) {
        Text(col.displayTitle(this.session.settings.titleLanguage))
          .fontSize(this.session.settings.scaledFont(15))
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Row({ space: 8 }) {
          Text(SubjectTypeCode.actionVerb(col.subjectType, col.collectionType))
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.session.accentStrongColor())
            .backgroundColor(this.session.accentSoftColor())
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(4)

          if (col.rate > 0) {
            Text(`我的评分 ${col.rate}`)
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.bgm_star'))
          }

          if (col.totalEpisodes > 0) {
            Text(`进度 ${col.epStatus}/${col.totalEpisodes}`)
              .fontSize(11)
              .fontColor($r('app.color.bgm_blue'))
          }
        }

        if (col.comment.length > 0) {
          Text(col.comment)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }

        BgmScoreBadge({ score: col.score, rank: col.rank, compact: true })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding(this.session.settings.cardPadding())
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
    .id(`tl_col_${col.subjectId}`)
    .onClick(() => {
      this.openSubjectById(col.subjectId, col.displayTitle(this.session.settings.titleLanguage), col.coverUrl, `tl_col_${col.subjectId}`);
    })
  }

  @Builder
  private buildLocalArchiveRow(rec: LocalTrackedRecord) {
    Row({ space: 12 }) {
      BgmNetworkImage({
        imgUrl: rec.coverUrl,
        imgWidth: 54,
        imgHeight: 76,
        imgRadius: DesignTokens.RADIUS_SM,
        fallbackIcon: $r('sys.symbol.picture'),
        fallbackIconSize: 18
      })

      Column({ space: 6 }) {
        Text(this.session.settings.formatTitle(rec.nameCn, rec.name))
          .fontSize(this.session.settings.scaledFont(14))
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Row({ space: 8 }) {
          Text(`已看 ${rec.watchedEpIds.length} / ${rec.totalEpisodes} 话`)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.bgm_blue'))
          if (rec.wishEpIds.length > 0) {
            Text(`想看 ${rec.wishEpIds.length}`)
              .fontSize(11)
              .fontColor($r('app.color.ep_queue_text'))
          }
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(15)
        .fontColor([$r('app.color.text_tertiary')])
    }
    .width('100%')
    .padding(this.session.settings.cardPadding())
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
    .id(`tl_loc_${rec.subjectId}`)
    .onClick(() => {
      this.openSubjectById(rec.subjectId, this.session.settings.formatTitle(rec.nameCn, rec.name), rec.coverUrl, `tl_loc_${rec.subjectId}`);
    })
  }

  build() {
    BgmImmersiveRefresh({
      refreshing: this.vm.isRefreshing,
      topOffset: this.topContentOffset,
      onRefresh: () => {
        this.vm.refresh();
      }
    }) {
      List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
        ListItem() {
          Column()
            .width('100%')
            .height(Math.max(0, this.topContentOffset + 8 - this.session.settings.listSpace()))
        }

        ListItem() {
          this.buildProfileHeader()
        }
        .padding({ left: DesignTokens.pageMargin(this.session.breakpoint), right: DesignTokens.pageMargin(this.session.breakpoint) })

        if (this.session.isLoggedIn) {
          ListItem() {
            Column({ space: 4 }) {
              BgmNativeChipBar({
                labels: this.optionLabels(this.vm.mineSubjectTypeOptions),
                selectedIndex: this.selectedIndexByCode(this.vm.mineSubjectTypeOptions, this.vm.mineSubjectType),
                verticalPadding: 4,
                onSelectIndex: (idx: number) => {
                  if (idx >= 0 && idx < this.vm.mineSubjectTypeOptions.length) {
                    this.vm.selectMineSubjectType(this.vm.mineSubjectTypeOptions[idx].code);
                  }
                }
              })
              BgmNativeChipBar({
                labels: this.optionLabels(this.vm.mineStatusOptions),
                selectedIndex: this.selectedIndexByCode(this.vm.mineStatusOptions, this.vm.mineCollectionType),
                verticalPadding: 4,
                onSelectIndex: (idx: number) => {
                  if (idx >= 0 && idx < this.vm.mineStatusOptions.length) {
                    this.vm.selectMineStatus(this.vm.mineStatusOptions[idx].code);
                  }
                }
              })
            }
            .width('100%')
          }

          if (this.vm.isLoadingMine && this.vm.mineCollections.length === 0) {
            ListItem() {
              BgmLoadingView({ message: '加载个人收藏档案…' })
            }
          } else if (this.vm.mineError.length > 0 && this.vm.mineCollections.length === 0) {
            ListItem() {
              BgmErrorView({
                message: this.vm.mineError,
                onRetry: () => {
                  this.vm.loadMineCollections(false);
                }
              })
            }
          } else if (this.vm.mineCollections.length === 0) {
            ListItem() {
              BgmEmptyView({
                title: `暂无「${CollectionTypeCode.label(this.vm.mineCollectionType)}」收藏`,
                subtitle: '可在条目详情页标记收藏与评分'
              })
            }
          } else {
            ForEach(this.vm.mineCollections, (col: UserCollectionItem) => {
              ListItem() {
                this.buildCollectionRow(col)
              }
              .padding({ left: DesignTokens.pageMargin(this.session.breakpoint), right: DesignTokens.pageMargin(this.session.breakpoint) })
            }, (col: UserCollectionItem) => `mc_${col.subjectId}_${col.collectionType}_${col.epStatus}`)
          }
        } else if (this.vm.localTrackedRecords.length > 0) {
          ListItem() {
            SubHeaderV2({
              title: new SubHeaderV2Title({
                primaryTitle: '本地追番档案',
                secondaryTitle: `共 ${this.vm.localTrackedRecords.length} 部`
              })
            })
          }

          ForEach(this.vm.localTrackedRecords, (rec: LocalTrackedRecord) => {
            ListItem() {
              this.buildLocalArchiveRow(rec)
            }
            .padding({ left: DesignTokens.pageMargin(this.session.breakpoint), right: DesignTokens.pageMargin(this.session.breakpoint) })
          }, (rec: LocalTrackedRecord) => `loc_${rec.subjectId}_${rec.watchedEpIds.length}`)
        } else {
          ListItem() {
            BgmEmptyView({
              title: '时光机档案等待开启',
              subtitle: '可在「应用设置」中绑定 Bangumi Access Token 同步云端收藏与评分，或先在「发现 / 进度」中添加本地追番'
            })
          }
        }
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
        const curY: number = this.scroller.currentOffset()?.yOffset ?? 0;
        this.scrollDetector.onDidScroll(scrollOffset, curY, (hidden: boolean) => {
          this.session.setBarsHidden(hidden);
        });
      })
    }
  }
}
