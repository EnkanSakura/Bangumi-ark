import { HdsNavDestination, HdsNavDestinationTitleMode } from '@kit.UIDesignKit';
import { CollectionTypeCode, FilterOption, RouteNames, SubjectTypeCode } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import {
  CharacterDetailRouteParam,
  CharacterItem,
  EpisodeDetailRouteParam,
  EpisodeItem,
  PersonDetailRouteParam,
  RatingBucket,
  RelatedSubjectItem,
  StaffItem,
  SubjectCommentItem,
  SubjectDetailRouteParam,
  SubjectTagItem
} from '../model/BangumiModels';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { CardRectSnapshot, LongTakeTransform, LongTakeTransitionManager } from '../utils/LongTakeTransition';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { SubjectDetailViewModel } from '../viewmodel/SubjectDetailViewModel';
import {
  BgmEpisodeActionSheetContent,
  BgmEpisodeGridCell,
  BgmErrorView,
  BgmLoadingView,
  BgmNativeSegmentControl,
  BgmScoreBadge
} from '../views/components/CommonComponents';
import { BgmNetworkImage } from '../views/components/BgmNetworkImage';

@Builder
export function SubjectDetailPageBuilder() {
  SubjectDetailPage()
}

@ComponentV2
struct SubjectDetailPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();
  private vm: SubjectDetailViewModel = new SubjectDetailViewModel();

  @Local showCollectSheet: boolean = false;
  @Local showEpisodeSheet: boolean = false;
  @Local draftCollectionType: number = CollectionTypeCode.DOING;
  @Local draftRate: number = 8;
  @Local draftComment: string = '';
  @Local selectedEpisode: EpisodeItem | null = null;
  @Local menuEpisode: EpisodeItem = new EpisodeItem();
  @Local transitionScaleX: number = 1;
  @Local transitionScaleY: number = 1;
  @Local transitionTx: number = 0;
  @Local transitionTy: number = 0;
  @Local transitionRadius: number = 0;
  @Local transitionOpacity: number = 1;
  @Local isLongTakeActive: boolean = false;
  private navDestId: string = '';
  private hostWidthVp: number = 390;
  private hostHeightVp: number = 844;

  aboutToDisappear(): void {
    LongTakeTransitionManager.getInstance().unregisterTarget(this.navDestId);
  }

  private runLongTakeEnter(rect: CardRectSnapshot, onComplete: () => void): void {
    const mgr: LongTakeTransitionManager = LongTakeTransitionManager.getInstance();
    const initial: LongTakeTransform = LongTakeTransitionManager.computeInitialTransform(
      rect,
      this.hostWidthVp,
      this.hostHeightVp,
      mgr.getHostOriginX(),
      mgr.getHostOriginY()
    );
    this.isLongTakeActive = true;
    this.transitionScaleX = initial.scaleX;
    this.transitionScaleY = initial.scaleY;
    this.transitionTx = initial.translateX;
    this.transitionTy = initial.translateY;
    this.transitionRadius = initial.radiusVp;
    this.transitionOpacity = 0.88;
    try {
      this.getUIContext().animateTo({
        curve: LongTakeTransitionManager.createSpringCurve(false),
        onFinish: () => {
          this.isLongTakeActive = false;
          this.transitionRadius = 0;
          onComplete();
        }
      }, () => {
        this.transitionScaleX = 1;
        this.transitionScaleY = 1;
        this.transitionTx = 0;
        this.transitionTy = 0;
        this.transitionRadius = 0;
        this.transitionOpacity = 1;
      });
    } catch (e) {
      this.transitionScaleX = 1;
      this.transitionScaleY = 1;
      this.transitionTx = 0;
      this.transitionTy = 0;
      this.transitionRadius = 0;
      this.transitionOpacity = 1;
      this.isLongTakeActive = false;
      onComplete();
    }
  }

  private runLongTakeExit(rect: CardRectSnapshot, onComplete: () => void): void {
    const mgr: LongTakeTransitionManager = LongTakeTransitionManager.getInstance();
    const target: LongTakeTransform = LongTakeTransitionManager.computeInitialTransform(
      rect,
      this.hostWidthVp,
      this.hostHeightVp,
      mgr.getHostOriginX(),
      mgr.getHostOriginY()
    );
    this.isLongTakeActive = true;
    try {
      this.getUIContext().animateTo({
        curve: LongTakeTransitionManager.createSpringCurve(true),
        onFinish: () => {
          this.isLongTakeActive = false;
          onComplete();
        }
      }, () => {
        this.transitionScaleX = target.scaleX;
        this.transitionScaleY = target.scaleY;
        this.transitionTx = target.translateX;
        this.transitionTy = target.translateY;
        this.transitionRadius = target.radiusVp;
        this.transitionOpacity = 0.12;
      });
    } catch (e) {
      this.isLongTakeActive = false;
      onComplete();
    }
  }

  private readonly collectionStatusChoices: FilterOption[] = [
    new FilterOption('wish', '想看', CollectionTypeCode.WISH),
    new FilterOption('doing', '在看', CollectionTypeCode.DOING),
    new FilterOption('collect', '看过', CollectionTypeCode.COLLECT),
    new FilterOption('on_hold', '搁置', CollectionTypeCode.ON_HOLD),
    new FilterOption('dropped', '抛弃', CollectionTypeCode.DROPPED)
  ];

  private readonly rateChoices: number[] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];

  private showToast(msg: string): void {
    if (msg.length === 0) {
      return;
    }
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 1800 });
    } catch (e) {
      // Ignore toast failure
    }
  }

  private openCollectionEditor(): void {
    this.draftCollectionType = this.vm.userCollectionType > 0 ? this.vm.userCollectionType : CollectionTypeCode.DOING;
    this.draftRate = this.vm.userRate > 0 ? this.vm.userRate : 8;
    this.draftComment = this.vm.userComment;
    this.showCollectSheet = true;
  }

  private openEpisodeActionMenu(ep: EpisodeItem): void {
    this.selectedEpisode = ep;
    this.menuEpisode = ep;
    this.showEpisodeSheet = true;
  }

  private pushRelatedSubject(rel: RelatedSubjectItem): void {
    const param: SubjectDetailRouteParam = {
      subjectId: rel.id,
      titleHint: rel.displayTitle(this.session.settings.titleLanguage),
      coverHint: rel.coverUrl
    };
    this.navPathStack.pushPathByName(RouteNames.SUBJECT_DETAIL, param);
  }

  private pushEpisodeDiscussion(ep: EpisodeItem): void {
    if (ep.id <= 0) {
      return;
    }
    const param: EpisodeDetailRouteParam = {
      episodeId: ep.id,
      subjectId: this.vm.subject.id,
      subjectTitle: this.vm.subject.displayTitle(this.session.settings.titleLanguage),
      epNumberText: ep.displayNumber(),
      epTitleHint: ep.displayTitle(this.session.settings.titleLanguage)
    };
    this.navPathStack.pushPathByName(RouteNames.EPISODE_DETAIL, param);
  }

  private pushCharacterDetail(ch: CharacterItem): void {
    if (ch.id <= 0) {
      return;
    }
    const param: CharacterDetailRouteParam = {
      characterId: ch.id,
      nameHint: ch.name,
      avatarHint: ch.avatarUrl
    };
    this.navPathStack.pushPathByName(RouteNames.CHARACTER_DETAIL, param);
  }

  private pushPersonDetail(st: StaffItem): void {
    if (st.id <= 0) {
      return;
    }
    const param: PersonDetailRouteParam = {
      personId: st.id,
      nameHint: st.name,
      avatarHint: st.avatarUrl
    };
    this.navPathStack.pushPathByName(RouteNames.PERSON_DETAIL, param);
  }

  private handleTapEpisode(ep: EpisodeItem): void {
    this.selectedEpisode = ep;
    const action: string = this.session.settings.episodeTapAction;
    if (action === 'sheet') {
      this.openEpisodeActionMenu(ep);
      return;
    }
    if (action === 'preview') {
      return;
    }
    this.vm.toggleEpisodeWatched(ep).then((msg: string) => {
      this.showToast(msg);
    });
  }

  private collectionChoiceLabels(): string[] {
    const out: string[] = [];
    for (let i: number = 0; i < this.collectionStatusChoices.length; i++) {
      out.push(SubjectTypeCode.actionVerb(this.vm.subject.subjectType, this.collectionStatusChoices[i].code));
    }
    return out;
  }

  private draftCollectionIndex(): number {
    for (let i: number = 0; i < this.collectionStatusChoices.length; i++) {
      if (this.collectionStatusChoices[i].code === this.draftCollectionType) {
        return i;
      }
    }
    return 1;
  }

  @Builder
  private buildCollectionSheet() {
    Column({ space: 16 }) {
      Row() {
        Text('收藏与评价')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Blank()
        Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
          SymbolGlyph($r('sys.symbol.xmark'))
            .fontSize(16)
            .fontColor([$r('app.color.text_secondary')])
        }
        .width(34)
        .height(34)
        .onClick(() => {
          this.showCollectSheet = false;
        })
      }
      .width('100%')

      Column({ space: 8 }) {
        Text('状态')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_secondary'))
        BgmNativeSegmentControl({
          labels: this.collectionChoiceLabels(),
          selectedIndex: this.draftCollectionIndex(),
          onSelectIndex: (idx: number) => {
            if (idx >= 0 && idx < this.collectionStatusChoices.length) {
              this.draftCollectionType = this.collectionStatusChoices[idx].code;
            }
          }
        })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Column({ space: 8 }) {
        Row() {
          Text('我的评分')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_secondary'))
          Blank()
          Text(this.draftRate > 0 ? `${this.draftRate} 分` : '暂不评分')
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.bgm_star'))
        }
        .width('100%')

        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.rateChoices, (scoreVal: number) => {
            Button(`${scoreVal}`, { type: ButtonType.Normal, stateEffect: true })
              .fontSize(13)
              .fontWeight(this.draftRate === scoreVal ? FontWeight.Bold : FontWeight.Regular)
              .fontColor(this.draftRate === scoreVal ? Color.White : $r('app.color.text_secondary'))
              .backgroundColor(this.draftRate === scoreVal ? $r('app.color.bgm_star') : $r('app.color.bg_surface_muted'))
              .width(34)
              .height(32)
              .padding(0)
              .borderRadius(DesignTokens.RADIUS_XS)
              .margin({ right: 6, bottom: 6 })
              .onClick(() => {
                this.draftRate = this.draftRate === scoreVal ? 0 : scoreVal;
              })
          }, (scoreVal: number) => `rate_${scoreVal}`)
        }
        .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      TextArea({ placeholder: '写下你的简评或吐槽（最多 200 字）…', text: this.draftComment })
        .width('100%')
        .height(92)
        .fontSize(14)
        .fontColor($r('app.color.text_primary'))
        .placeholderColor($r('app.color.text_tertiary'))
        .backgroundColor($r('app.color.bg_surface_muted'))
        .borderRadius(DesignTokens.RADIUS_SM)
        .onChange((val: string) => {
          this.draftComment = val;
        })

      Button(this.vm.isSavingCollection ? '正在同步…' : '保存并同步到 Bangumi', {
        type: ButtonType.Capsule,
        buttonStyle: ButtonStyleMode.EMPHASIZED
      })
        .width('100%')
        .height(44)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .enabled(!this.vm.isSavingCollection)
        .onClick(() => {
          this.vm.saveCloudCollection(this.draftCollectionType, this.draftRate, this.draftComment).then((msg: string) => {
            this.showToast(msg);
            this.showCollectSheet = false;
          });
        })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 18, bottom: 28 })
  }

  @Builder
  private buildEpisodeSheet() {
    BgmEpisodeActionSheetContent({
      episode: this.menuEpisode,
      subjectTitle: this.vm.subject.displayTitle(this.session.settings.titleLanguage),
      showDiscussionAction: true,
      onSelectStatus: (statusCode: number) => {
        const epRef: EpisodeItem = this.menuEpisode;
        this.showEpisodeSheet = false;
        this.vm.setEpisodeStatus(epRef, statusCode).then((msg: string) => {
          this.showToast(msg);
        });
      },
      onWatchUpTo: () => {
        const epRef: EpisodeItem = this.menuEpisode;
        this.showEpisodeSheet = false;
        this.vm.watchUpToEpisode(epRef).then((msg: string) => {
          this.showToast(msg);
        });
      },
      onOpenDiscussion: () => {
        const epRef: EpisodeItem = this.menuEpisode;
        this.showEpisodeSheet = false;
        this.pushEpisodeDiscussion(epRef);
      },
      onClose: () => {
        this.showEpisodeSheet = false;
      }
    })
  }

  @Builder
  private buildHeroCard() {
    Column({ space: 14 }) {
      Row({ space: 14 }) {
        BgmNetworkImage({
          imgUrl: this.vm.subject.coverLargeUrl.length > 0 ? this.vm.subject.coverLargeUrl : this.vm.subject.coverUrl,
          imgWidth: 106,
          imgHeight: 150,
          imgRadius: DesignTokens.RADIUS_SM,
          fallbackIcon: $r('sys.symbol.picture'),
          fallbackIconSize: 28
        })

        Column({ space: 6 }) {
          Text(this.vm.subject.displayTitle(this.session.settings.titleLanguage))
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .maxLines(3)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .lineHeight(24)

          if (this.vm.subject.subTitle(this.session.settings.titleLanguage).length > 0) {
            Text(this.vm.subject.subTitle(this.session.settings.titleLanguage))
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }

          Row({ space: 6 }) {
            Text(SubjectTypeCode.label(this.vm.subject.subjectType))
              .fontSize(11)
              .fontColor(this.session.accentStrongColor())
              .backgroundColor(this.session.accentSoftColor())
              .padding({ left: 7, right: 7, top: 2, bottom: 2 })
              .borderRadius(4)

            if (this.vm.subject.platform.length > 0) {
              Text(this.vm.subject.platform)
                .fontSize(11)
                .fontColor($r('app.color.text_secondary'))
                .backgroundColor($r('app.color.bg_surface_muted'))
                .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                .borderRadius(4)
            }

            if (this.vm.subject.totalEpisodes > 0) {
              Text(`共 ${this.vm.subject.totalEpisodes} 话`)
                .fontSize(11)
                .fontColor($r('app.color.text_secondary'))
            }
          }

          if (this.vm.subject.airDate.length > 0) {
            Text(`放送 / 发行：${this.vm.subject.airDate}`)
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
          }

          BgmScoreBadge({
            score: this.vm.subject.score,
            rank: this.vm.subject.rank,
            compact: false
          })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      if (this.session.isLoggedIn) {
        Button(this.vm.userCollectionType > 0
          ? `${SubjectTypeCode.actionVerb(this.vm.subject.subjectType, this.vm.userCollectionType)}${this.vm.userRate > 0 ? ` · ${this.vm.userRate} 分` : ''}  (修改)`
          : '收藏 / 评分', {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.EMPHASIZED
        })
          .width('100%')
          .height(42)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .onClick(() => {
            this.openCollectionEditor();
          })
      } else {
        Button(this.vm.isLocallyTracked ? '已在「进度」追番中（点击移出）' : '加入「进度」追番格子', {
          type: ButtonType.Capsule,
          buttonStyle: this.vm.isLocallyTracked ? ButtonStyleMode.NORMAL : ButtonStyleMode.EMPHASIZED
        })
          .width('100%')
          .height(42)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .onClick(() => {
            this.vm.toggleLocalTrack().then((msg: string) => {
              this.showToast(msg);
            });
          })
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
  }

  @Builder
  private buildRatingDistributionCard() {
    Column({ space: 10 }) {
      Row() {
        Text('评分分布')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Blank()
        Text(`${this.vm.subject.ratingTotal} 人评`)
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
      }
      .width('100%')

      Row({ space: 6 }) {
        ForEach(this.vm.subject.ratingBuckets, (bucket: RatingBucket) => {
          Column({ space: 4 }) {
            Stack({ alignContent: Alignment.Bottom }) {
              Column()
                .width(14)
                .height(60)
                .borderRadius(4)
                .backgroundColor($r('app.color.bg_surface_muted'))
              Column()
                .width(14)
                .height(Math.max(4, Math.round(bucket.ratio * 60)))
                .borderRadius(4)
                .backgroundColor(bucket.score >= 8 ? this.session.accentColor() : $r('app.color.ep_watched_bg'))
            }
            Text(`${bucket.score}`)
              .fontSize(10)
              .fontColor($r('app.color.text_tertiary'))
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Center)
        }, (bucket: RatingBucket) => `rb_${bucket.score}`)
      }
      .width('100%')
      .padding({ top: 4, bottom: 4 })

      Row() {
        Text(`想看 ${this.vm.subject.wishCount}`)
          .fontSize(11)
          .fontColor($r('app.color.text_secondary'))
        Blank()
        Text(`在看 ${this.vm.subject.doingCount}`)
          .fontSize(11)
          .fontColor($r('app.color.bgm_blue'))
        Blank()
        Text(`看过 ${this.vm.subject.collectCount}`)
          .fontSize(11)
          .fontColor($r('app.color.text_secondary'))
        Blank()
        Text(`搁置 ${this.vm.subject.onHoldCount}`)
          .fontSize(11)
          .fontColor($r('app.color.text_tertiary'))
        Blank()
        Text(`抛弃 ${this.vm.subject.droppedCount}`)
          .fontSize(11)
          .fontColor($r('app.color.text_tertiary'))
      }
      .width('100%')
      .padding({ top: 6 })
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
  }

  @Builder
  private buildTagsCard() {
    Column({ space: 8 }) {
      Text('大家将此条目贴上了标签')
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.vm.subject.tags, (tag: SubjectTagItem) => {
          Row({ space: 4 }) {
            Text(tag.name)
              .fontSize(12)
              .fontColor($r('app.color.text_primary'))
            Text(`${tag.count}`)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
          }
          .padding({ left: 9, right: 9, top: 4, bottom: 4 })
          .margin({ right: 6, bottom: 6 })
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_PILL)
        }, (tag: SubjectTagItem) => `tag_${tag.name}`)
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private buildEpisodesCard() {
    Column({ space: 10 }) {
      Row() {
        Text('章节进度格子')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Blank()
        Text('轻触切换 · 长按批量/五态')
          .fontSize(11)
          .fontColor(this.session.accentStrongColor())
      }
      .width('100%')

      Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
        ForEach(this.vm.episodes, (ep: EpisodeItem) => {
          Column() {
            BgmEpisodeGridCell({
              episode: ep,
              onTapEpisode: (target: EpisodeItem) => {
                this.handleTapEpisode(target);
              },
              onLongPressEpisode: (target: EpisodeItem) => {
                this.openEpisodeActionMenu(target);
              }
            })
          }
          .margin({ right: 6, bottom: 6 })
        }, (ep: EpisodeItem) => `dep_${ep.id}_${ep.userStatus}`)
      }
      .width('100%')

      if (this.selectedEpisode !== null) {
        Column({ space: 6 }) {
          Row({ space: 8 }) {
            Text(`EP.${this.selectedEpisode.displayNumber()}  ${this.selectedEpisode.displayTitle()}`)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)

            Text('更多状态 / 看到这里')
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.session.accentStrongColor())
              .backgroundColor(this.session.accentSoftColor())
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .borderRadius(DesignTokens.RADIUS_PILL)
              .onClick(() => {
                if (this.selectedEpisode !== null) {
                  this.openEpisodeActionMenu(this.selectedEpisode);
                }
              })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          Row({ space: 12 }) {
            if (this.selectedEpisode.airDate.length > 0) {
              Text(`首播：${this.selectedEpisode.airDate}`)
                .fontSize(11)
                .fontColor($r('app.color.text_tertiary'))
            }
            if (this.selectedEpisode.duration.length > 0) {
              Text(`时长：${this.selectedEpisode.duration}`)
                .fontSize(11)
                .fontColor($r('app.color.text_tertiary'))
            }
            Text(`查看讨论 (${this.selectedEpisode.commentCount}) ›`)
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.bgm_blue'))
              .onClick(() => {
                if (this.selectedEpisode !== null) {
                  this.pushEpisodeDiscussion(this.selectedEpisode);
                }
              })
          }
          if (this.selectedEpisode.desc.length > 0) {
            Text(this.selectedEpisode.desc)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(3)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .lineHeight(18)
          }
        }
        .width('100%')
        .padding(10)
        .backgroundColor($r('app.color.bg_surface_muted'))
        .borderRadius(DesignTokens.RADIUS_SM)
        .alignItems(HorizontalAlign.Start)
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
  }

  @Builder
  private buildSummaryCard() {
    Column({ space: 6 }) {
      Text('简介')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      Text(this.vm.subject.summary)
        .fontSize(14)
        .fontColor($r('app.color.text_secondary'))
        .lineHeight(22)
        .maxLines(this.vm.summaryExpanded ? 40 : 4)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(this.vm.summaryExpanded ? '收起简介' : '展开全部')
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.session.accentStrongColor())
        .onClick(() => {
          this.vm.toggleSummary();
        })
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
      Text('登场角色')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')

      List({ space: 10 }) {
        ForEach(this.vm.characters, (ch: CharacterItem) => {
          ListItem() {
            Column({ space: 5 }) {
              BgmNetworkImage({
                imgUrl: ch.avatarUrl,
                imgWidth: 64,
                imgHeight: 64,
                imgRadius: 32,
                fallbackIcon: $r('sys.symbol.person_fill'),
                fallbackIconSize: 24
              })
              Text(ch.name)
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width(72)
                .textAlign(TextAlign.Center)
              Text(ch.relation)
                .fontSize(10)
                .fontColor($r('app.color.text_tertiary'))
                .maxLines(1)
            }
            .width(72)
            .alignItems(HorizontalAlign.Center)
            .onClick(() => {
              this.pushCharacterDetail(ch);
            })
          }
        }, (ch: CharacterItem) => `ch_${ch.id}_${ch.relation}`)
      }
      .listDirection(Axis.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
      .height(104)
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
  }

  @Builder
  private buildStaffCard() {
    Column({ space: 10 }) {
      Row() {
        Text('制作人员 (Staff)')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Blank()
        if (this.vm.staffList.length > 8) {
          Text(this.vm.staffExpanded ? '收起' : `展开全部 (${this.vm.staffList.length})`)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.session.accentStrongColor())
            .onClick(() => {
              this.vm.toggleStaffExpanded();
            })
        }
      }
      .width('100%')

      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
        ForEach(this.vm.visibleStaff, (st: StaffItem) => {
          Row({ space: 8 }) {
            BgmNetworkImage({
              imgUrl: st.avatarUrl,
              imgWidth: 34,
              imgHeight: 34,
              imgRadius: 17,
              fallbackIcon: $r('sys.symbol.person_fill'),
              fallbackIconSize: 14
            })

            Column({ space: 2 }) {
              Text(st.name)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(st.eps.length > 0 ? `${st.relation} · ${st.eps}` : st.relation)
                .fontSize(11)
                .fontColor($r('app.color.bgm_blue'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
          }
          .width('48.8%')
          .padding(8)
          .margin({ bottom: 8 })
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .onClick(() => {
            this.pushPersonDetail(st);
          })
        }, (st: StaffItem) => `st_${st.id}_${st.relation}`)
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
  }

  @Builder
  private buildRelationsCard() {
    Column({ space: 10 }) {
      Text('关联条目')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')

      List({ space: 10 }) {
        ForEach(this.vm.relations, (rel: RelatedSubjectItem) => {
          ListItem() {
            Column({ space: 5 }) {
              BgmNetworkImage({
                imgUrl: rel.coverUrl,
                imgWidth: 86,
                imgHeight: 120,
                imgRadius: DesignTokens.RADIUS_SM,
                fallbackIcon: $r('sys.symbol.picture'),
                fallbackIconSize: 20
              })
              Text(rel.relation)
                .fontSize(10)
                .fontColor(this.session.accentStrongColor())
                .maxLines(1)
              Text(rel.displayTitle())
                .fontSize(12)
                .fontColor($r('app.color.text_primary'))
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width(86)
            }
            .width(86)
            .alignItems(HorizontalAlign.Start)
            .onClick(() => {
              this.pushRelatedSubject(rel);
            })
          }
        }, (rel: RelatedSubjectItem) => `rel_${rel.id}_${rel.relation}`)
      }
      .listDirection(Axis.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
      .height(176)
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
  }

  @Builder
  private buildCommentsCard() {
    Column({ space: 12 }) {
      Row() {
        Text('吐槽箱')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Blank()
        Text(`最新 ${this.vm.comments.length} 条短评`)
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
      }
      .width('100%')

      ForEach(this.vm.comments, (cmt: SubjectCommentItem, idx: number) => {
        Column({ space: 8 }) {
          if (idx > 0) {
            Divider()
              .strokeWidth(0.5)
              .color($r('app.color.border_subtle'))
          }

          Row({ space: 10 }) {
            BgmNetworkImage({
              imgUrl: cmt.userAvatar,
              imgWidth: 34,
              imgHeight: 34,
              imgRadius: 17,
              fallbackIcon: $r('sys.symbol.person_fill'),
              fallbackIconSize: 15
            })

            Column({ space: 4 }) {
              Row({ space: 6 }) {
                Text(cmt.userName.length > 0 ? cmt.userName : 'Bangumi 成员')
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .constraintSize({ maxWidth: 130 })

                if (cmt.rating > 0) {
                  Row({ space: 2 }) {
                    SymbolGlyph($r('sys.symbol.star_fill'))
                      .fontSize(10)
                      .fontColor([$r('app.color.bgm_star')])
                    Text(`${cmt.rating}`)
                      .fontSize(11)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.bgm_star'))
                  }
                }

                if (cmt.statusText.length > 0) {
                  Text(cmt.statusText)
                    .fontSize(10)
                    .fontColor(this.session.accentStrongColor())
                    .backgroundColor(this.session.accentSoftColor())
                    .padding({ left: 5, right: 5, top: 1, bottom: 1 })
                    .borderRadius(4)
                }

                Blank()

                if (cmt.timeText.length > 0) {
                  Text(cmt.timeText)
                    .fontSize(11)
                    .fontColor($r('app.color.text_tertiary'))
                }
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              Text(cmt.content)
                .fontSize(13)
                .fontColor($r('app.color.text_secondary'))
                .lineHeight(20)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)
        }
        .width('100%')
      }, (cmt: SubjectCommentItem) => cmt.id)
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
  }

  @Builder
  private buildSingleColumnBody() {
    List({ space: 12, scroller: this.scroller }) {
      ListItem() {
        this.buildHeroCard()
      }

      if (this.vm.episodes.length > 0) {
        ListItem() {
          this.buildEpisodesCard()
        }
      }

      if (this.vm.subject.ratingTotal > 0) {
        ListItem() {
          this.buildRatingDistributionCard()
        }
      }

      if (this.vm.subject.summary.length > 0) {
        ListItem() {
          this.buildSummaryCard()
        }
      }

      if (this.vm.subject.tags.length > 0) {
        ListItem() {
          this.buildTagsCard()
        }
      }

      if (this.vm.characters.length > 0) {
        ListItem() {
          this.buildCharactersCard()
        }
      }

      if (this.vm.staffList.length > 0) {
        ListItem() {
          this.buildStaffCard()
        }
      }

      if (this.vm.relations.length > 0) {
        ListItem() {
          this.buildRelationsCard()
        }
      }

      if (this.vm.comments.length > 0) {
        ListItem() {
          this.buildCommentsCard()
        }
      }

      ListItem() {
        Column().height(this.session.bottomAvoidHeight + 20)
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
  }

  @Builder
  private buildDualPaneBody() {
    Row({ space: 14 }) {
      // Left rail: Hero + Rating Distribution + Tags
      List({ space: 12 }) {
        ListItem() {
          this.buildHeroCard()
        }

        if (this.vm.subject.ratingTotal > 0) {
          ListItem() {
            this.buildRatingDistributionCard()
          }
        }

        if (this.vm.subject.tags.length > 0) {
          ListItem() {
            this.buildTagsCard()
          }
        }
      }
      .width('38%')
      .constraintSize({ minWidth: 280, maxWidth: 420 })
      .height('100%')
      .clip(false)
      .contentStartOffset(8)
      .contentEndOffset(this.session.bottomAvoidHeight + 24)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)

      // Right main column: Episodes + Summary + Characters + Staff + Relations + Comments
      List({ space: 12, scroller: this.scroller }) {
        if (this.vm.episodes.length > 0) {
          ListItem() {
            this.buildEpisodesCard()
          }
        }

        if (this.vm.subject.summary.length > 0) {
          ListItem() {
            this.buildSummaryCard()
          }
        }

        if (this.vm.characters.length > 0) {
          ListItem() {
            this.buildCharactersCard()
          }
        }

        if (this.vm.staffList.length > 0) {
          ListItem() {
            this.buildStaffCard()
          }
        }

        if (this.vm.relations.length > 0) {
          ListItem() {
            this.buildRelationsCard()
          }
        }

        if (this.vm.comments.length > 0) {
          ListItem() {
            this.buildCommentsCard()
          }
        }
      }
      .layoutWeight(1)
      .height('100%')
      .clip(false)
      .contentStartOffset(8)
      .contentEndOffset(this.session.bottomAvoidHeight + 24)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .padding({ left: DesignTokens.SPACE_LG, right: DesignTokens.SPACE_LG })
    .alignItems(VerticalAlign.Top)
  }

  build() {
    HdsNavDestination() {
      Column() {
        if (this.vm.isLoading && this.vm.subject.id === 0) {
          Scroll(this.scroller) {
            BgmLoadingView({ message: '加载条目详情…' })
          }
          .clip(false)
          .width('100%')
          .height('100%')
        } else if (this.vm.errorMessage.length > 0 && this.vm.subject.id === 0) {
          Scroll(this.scroller) {
            BgmErrorView({
              message: this.vm.errorMessage,
              onRetry: () => {
                this.vm.load(this.vm.subject.id, this.vm.subject.displayTitle(), this.vm.subject.coverUrl);
              }
            })
          }
          .clip(false)
          .width('100%')
          .height('100%')
        } else if (this.session.isWideScreen()) {
          this.buildDualPaneBody()
        } else {
          this.buildSingleColumnBody()
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_canvas'))
      .bindSheet(this.showCollectSheet, this.buildCollectionSheet(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        dragBar: true,
        showClose: false,
        systemMaterial: ImmersiveHelper.buildSheetMaterial(this.session.settings.materialStyle),
        onDisappear: () => {
          this.showCollectSheet = false;
        }
      })
      .bindSheet(this.showEpisodeSheet, this.buildEpisodeSheet(), {
        detents: [SheetSize.FIT_CONTENT, SheetSize.MEDIUM],
        dragBar: true,
        showClose: false,
        systemMaterial: ImmersiveHelper.buildSheetMaterial(this.session.settings.materialStyle),
        onDisappear: () => {
          this.showEpisodeSheet = false;
        }
      })
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: true,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: this.vm.subject.displayTitle(this.session.settings.titleLanguage).length > 0
            ? this.vm.subject.displayTitle(this.session.settings.titleLanguage)
            : '条目详情'
        }
      }
    })
    .bindToScrollable([this.scroller])
    .withTheme({ enableThemeColorMode: true })
    .backgroundColor($r('app.color.bg_canvas'))
    .scale({ x: this.transitionScaleX, y: this.transitionScaleY })
    .translate({ x: this.transitionTx, y: this.transitionTy })
    .borderRadius(this.transitionRadius)
    .clip(this.isLongTakeActive)
    .opacity(this.transitionOpacity)
    .onSizeChange((_oldSize: SizeOptions, newSize: SizeOptions) => {
      if (typeof newSize.width === 'number' && newSize.width > 0) {
        this.hostWidthVp = newSize.width;
      }
      if (typeof newSize.height === 'number' && newSize.height > 0) {
        this.hostHeightVp = newSize.height;
      }
    })
    .onReady((ctx: NavDestinationContext) => {
      this.navPathStack = ctx.pathStack;
      this.navDestId = ctx.navDestinationId ?? '';
      if (this.navDestId.length > 0) {
        LongTakeTransitionManager.getInstance().registerTarget(this.navDestId, {
          onEnter: (rect: CardRectSnapshot, onComplete: () => void) => {
            this.runLongTakeEnter(rect, onComplete);
          },
          onExit: (rect: CardRectSnapshot, onComplete: () => void) => {
            this.runLongTakeExit(rect, onComplete);
          }
        });
      }
      const param: SubjectDetailRouteParam | undefined = ctx.pathInfo.param as SubjectDetailRouteParam | undefined;
      if (param !== undefined && param.subjectId > 0) {
        this.vm.load(param.subjectId, param.titleHint ?? '', param.coverHint ?? '');
      }
    })
  }
}
