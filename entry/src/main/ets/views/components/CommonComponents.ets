import {
  CapsuleSegmentButtonV2,
  ChipGroupV2,
  ChipGroupV2ItemConfig,
  ChipGroupV2Items,
  ChipGroupV2ItemStyle,
  ChipGroupV2Padding,
  ChipGroupV2Space,
  ChipV2Size,
  ColorMetrics,
  LengthMetrics,
  SegmentButtonV2ItemOptions,
  SegmentButtonV2Items
} from '@kit.ArkUI';
import { EpisodeStatusCode } from '../../common/Constants';
import { DesignTokens } from '../../common/DesignTokens';
import { ThemePalette } from '../../common/ThemePalette';
import { EpisodeItem } from '../../model/BangumiModels';
import { ImmersiveHelper } from '../../utils/ImmersiveHelper';
import { AppSessionStore } from '../../viewmodel/AppSessionStore';

/**
 * Native HarmonyOS API 26 ChipGroupV2 wrapper for horizontal single-select filter bars.
 * Automatically tracks AppSessionStore theme accent color and optional TitleBar immersive material.
 */
@ComponentV2
export struct BgmNativeChipBar {
  @Param labels: string[] = [];
  @Param selectedIndex: number = 0;
  @Param inTitleBar: boolean = false;
  @Param horizontalSpace: number = -1;
  @Param verticalPadding: number = 6;
  @Event onSelectIndex: (index: number) => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  @Local chipItems: ChipGroupV2Items = new ChipGroupV2Items([]);
  @Local itemStyle: ChipGroupV2ItemStyle = new ChipGroupV2ItemStyle({ size: ChipV2Size.SMALL });

  aboutToAppear(): void {
    this.rebuildItems();
    this.rebuildStyle();
  }

  @Monitor('labels')
  onLabelsChanged(): void {
    this.rebuildItems();
  }

  @Monitor('session.settings.themeColorKey', 'session.settings.customThemeHex', 'session.settings.colorMode', 'session.isSystemDark', 'session.settings.materialStyle', 'session.settingsVersion')
  onThemeChanged(): void {
    this.rebuildStyle();
  }

  private rebuildItems(): void {
    const configs: ChipGroupV2ItemConfig[] = [];
    for (let i: number = 0; i < this.labels.length; i++) {
      configs.push({
        label: { text: this.labels[i] }
      });
    }
    this.chipItems = new ChipGroupV2Items(configs);
  }

  private rebuildStyle(): void {
    const dark: boolean = this.session.isEffectiveDarkMode();
    this.itemStyle = new ChipGroupV2ItemStyle({
      size: ChipV2Size.SMALL,
      backgroundColor: ThemePalette.safeColorMetrics(dark ? '#FF323539' : '#FFF1EFF2'),
      fontColor: ThemePalette.safeColorMetrics(dark ? '#FFA4A8B2' : '#FF6D6872'),
      selectedFontColor: ThemePalette.safeColorMetrics(Color.White),
      selectedBackgroundColor: this.session.accentColorMetrics(),
      backgroundSystemMaterial: this.inTitleBar
        ? ImmersiveHelper.buildTitleBarControlMaterial(this.session.settings.materialStyle, true)
        : undefined
    });
  }

  build() {
    if (this.chipItems.length > 0) {
      ChipGroupV2({
        items: this.chipItems,
        selectedIndexes: [this.selectedIndex >= 0 && this.selectedIndex < this.chipItems.length ? this.selectedIndex : 0],
        itemStyle: this.itemStyle,
        multiple: false,
        chipGroupSpace: new ChipGroupV2Space({
          itemSpace: DesignTokens.SPACE_SM,
          startSpace: this.horizontalSpace >= 0 ? this.horizontalSpace : DesignTokens.pageMargin(this.session.contentBreakpoint),
          endSpace: this.horizontalSpace >= 0 ? this.horizontalSpace : DesignTokens.pageMargin(this.session.contentBreakpoint)
        }),
        chipGroupPadding: new ChipGroupV2Padding({
          top: this.verticalPadding,
          bottom: this.verticalPadding
        }),
        onChange: (indexes: Array<number>) => {
          if (indexes.length > 0) {
            this.onSelectIndex(indexes[0]);
          }
        }
      })
    }
  }
}

/**
 * Native HarmonyOS CapsuleSegmentButtonV2 wrapper for 2-5 option single-select settings & sort controls.
 */
@ComponentV2
export struct BgmNativeSegmentControl {
  @Param labels: string[] = [];
  @Param selectedIndex: number = 0;
  @Event onSelectIndex: (index: number) => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  @Local segmentItems: SegmentButtonV2Items = new SegmentButtonV2Items([]);

  aboutToAppear(): void {
    this.rebuildItems();
  }

  @Monitor('labels')
  onLabelsChanged(): void {
    this.rebuildItems();
  }

  private rebuildItems(): void {
    const opts: SegmentButtonV2ItemOptions[] = [];
    for (let i: number = 0; i < this.labels.length; i++) {
      opts.push({ text: this.labels[i] });
    }
    this.segmentItems = new SegmentButtonV2Items(opts);
  }

  build() {
    if (this.segmentItems.length >= 2) {
      CapsuleSegmentButtonV2({
        items: this.segmentItems,
        selectedIndex: this.selectedIndex >= 0 && this.selectedIndex < this.segmentItems.length ? this.selectedIndex : 0,
        itemSelectedBackgroundColor: this.session.accentColorMetrics(),
        itemSelectedFontColor: ThemePalette.safeColorMetrics(Color.White),
        itemFontColor: ThemePalette.safeColorMetrics(this.session.isEffectiveDarkMode() ? '#FFA4A8B2' : '#FF6D6872'),
        buttonBackgroundColor: ThemePalette.safeColorMetrics(this.session.isEffectiveDarkMode() ? '#FF323539' : '#FFF1EFF2'),
        itemFontSize: LengthMetrics.fp(13),
        itemSelectedFontSize: LengthMetrics.fp(13),
        enableStateAnimation: true,
        onItemClicked: (idx: number) => {
          this.onSelectIndex(idx);
        }
      })
    }
  }
}

/**
 * Immersive-safe Pull-to-Refresh wrapper.
 * Keeps child scroll views full-bleed underneath the transparent blurred HdsNavigation titleBar,
 * while rendering the native LoadingProgress indicator cleanly BELOW the titleBar + sub-tab bar
 * (never blurred underneath the status bar!).
 */
@ComponentV2
export struct BgmImmersiveRefresh {
  @Param refreshing: boolean = false;
  @Param topOffset: number = 80;
  @Event onRefresh: () => void = () => {};
  @BuilderParam content: () => void = this.emptyContent;

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  @Local pullOffset: number = 0;
  @Local refreshStatus: RefreshStatus = RefreshStatus.Inactive;

  @Builder
  private emptyContent() {
  }

  @Builder
  private suppressedDefaultSlot() {
    Column()
      .width('100%')
      .height(1)
  }

  private refreshStatusText(): string {
    if (this.refreshStatus === RefreshStatus.Refresh) {
      return '正在刷新…';
    }
    if (this.refreshStatus === RefreshStatus.OverDrag) {
      return '释放立即刷新';
    }
    if (this.refreshStatus === RefreshStatus.Done) {
      return '刷新完成';
    }
    return '下拉刷新';
  }

  private indicatorOpacity(): number {
    if (this.refreshStatus === RefreshStatus.Refresh) {
      return 1;
    }
    if (this.pullOffset <= 10) {
      return 0;
    }
    const ratio: number = (this.pullOffset - 10) / 38;
    return ratio > 1 ? 1 : ratio;
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Refresh({
        refreshing: this.refreshing,
        builder: this.suppressedDefaultSlot()
      }) {
        Column() {
          this.content()
        }
        .width('100%')
        .height('100%')
        .clip(false)
        .alignItems(HorizontalAlign.Center)
      }
      .refreshOffset(64)
      .pullDownRatio(0.68)
      .clip(false)
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_canvas'))
      .onOffsetChange((offset: number) => {
        this.pullOffset = offset > 0 ? offset : 0;
      })
      .onStateChange((state: RefreshStatus) => {
        this.refreshStatus = state;
      })
      .onRefreshing(() => {
        this.onRefresh();
      })

      if (this.pullOffset > 6 || this.refreshStatus === RefreshStatus.Refresh) {
        Row({ space: 8 }) {
          LoadingProgress()
            .width(24)
            .height(24)
            .color(this.session.accentColor())
          Text(this.refreshStatusText())
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .height(Math.max(40, Math.min(this.pullOffset > 0 ? this.pullOffset : 56, 72)))
        .margin({ top: this.topOffset })
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .opacity(this.indicatorOpacity())
        .hitTestBehavior(HitTestMode.None)
      }
    }
    .clip(false)
    .width('100%')
    .height('100%')
  }
}

@ComponentV2
export struct BgmScoreBadge {
  @Param score: number = 0;
  @Param rank: number = 0;
  @Param compact: boolean = false;

  @Local session: AppSessionStore = AppSessionStore.getInstance();

  build() {
    Row({ space: 6 }) {
      if (this.score > 0) {
        Row({ space: 3 }) {
          SymbolGlyph($r('sys.symbol.star_fill'))
            .fontSize(this.compact ? 11 : 13)
            .fontColor([$r('app.color.bgm_star')])
          Text(this.score.toFixed(1))
            .fontSize(this.compact ? 12 : 14)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.bgm_star'))
        }
      } else {
        Text('暂无评分')
          .fontSize(11)
          .fontColor($r('app.color.text_tertiary'))
      }

      if (this.rank > 0) {
        Text(`#${this.rank}`)
          .fontSize(11)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.session.accentStrongColor())
          .backgroundColor(this.session.accentSoftColor())
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .borderRadius(DesignTokens.RADIUS_XS)
      }
    }
    .alignItems(VerticalAlign.Center)
  }
}

@ComponentV2
export struct BgmEpisodeGridCell {
  @Param episode: EpisodeItem = new EpisodeItem();
  @Event onTapEpisode: (ep: EpisodeItem) => void = () => {};
  @Event onLongPressEpisode: (ep: EpisodeItem) => void = () => {};
  @Local pressedScale: number = 1.0;

  @Local session: AppSessionStore = AppSessionStore.getInstance();

  private cellBgColor(): ResourceColor {
    if (this.episode.userStatus === EpisodeStatusCode.WATCHED) {
      return $r('app.color.ep_watched_bg');
    }
    if (this.episode.userStatus === EpisodeStatusCode.WISH) {
      return $r('app.color.ep_queue_bg');
    }
    if (this.episode.userStatus === EpisodeStatusCode.DROPPED) {
      return $r('app.color.ep_drop_bg');
    }
    return this.episode.isAired() ? $r('app.color.ep_air_bg') : $r('app.color.ep_na_bg');
  }

  private cellTextColor(): ResourceColor {
    if (this.episode.userStatus === EpisodeStatusCode.WATCHED) {
      return $r('app.color.ep_watched_text');
    }
    if (this.episode.userStatus === EpisodeStatusCode.WISH) {
      return $r('app.color.ep_queue_text');
    }
    if (this.episode.userStatus === EpisodeStatusCode.DROPPED) {
      return $r('app.color.ep_drop_text');
    }
    return this.episode.isAired() ? $r('app.color.ep_air_text') : $r('app.color.ep_na_text');
  }

  private cellBorderColor(): ResourceColor {
    if (this.episode.userStatus === EpisodeStatusCode.WATCHED) {
      return $r('app.color.ep_watched_bg');
    }
    if (this.episode.userStatus === EpisodeStatusCode.WISH) {
      return $r('app.color.ep_queue_text');
    }
    if (this.episode.userStatus === EpisodeStatusCode.NOT_COLLECTED && this.episode.isAired()) {
      return $r('app.color.bgm_blue');
    }
    return Color.Transparent;
  }

  build() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Text(this.episode.displayNumber())
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.cellTextColor())
        .decoration({
          type: this.episode.userStatus === EpisodeStatusCode.DROPPED
            ? TextDecorationType.LineThrough
            : TextDecorationType.None
        })
        .maxLines(1)
    }
    .constraintSize({ minWidth: 36, minHeight: 30 })
    .padding({ left: 6, right: 6, top: 0, bottom: 0 })
    .backgroundColor(this.cellBgColor())
    .border({ width: 0.8, color: this.cellBorderColor() })
    .borderRadius(DesignTokens.RADIUS_XS)
    .scale({ x: this.pressedScale, y: this.pressedScale })
    .onClick(() => {
      if (this.session.settings.enableGridHaptic) {
        ImmersiveHelper.triggerLightHaptic(true);
        try {
          this.getUIContext().animateTo({ duration: 120, curve: Curve.EaseOut }, () => {
            this.pressedScale = 0.88;
          });
          setTimeout(() => {
            try {
              this.getUIContext().animateTo({ duration: 180, curve: Curve.EaseOut }, () => {
                this.pressedScale = 1.0;
              });
            } catch (e) {
              this.pressedScale = 1.0;
            }
          }, 120);
        } catch (e) {
          this.pressedScale = 1.0;
        }
      }
      this.onTapEpisode(this.episode);
    })
    .gesture(
      LongPressGesture({ repeat: false, duration: 380 })
        .onAction(() => {
          ImmersiveHelper.triggerLightHaptic(this.session.settings.enableGridHaptic);
          this.onLongPressEpisode(this.episode);
        })
    )
  }
}

@ComponentV2
export struct BgmEpisodeActionSheetContent {
  @Param episode: EpisodeItem = new EpisodeItem();
  @Param subjectTitle: string = '';
  @Param showDiscussionAction: boolean = true;
  @Event onSelectStatus: (statusCode: number) => void = () => {};
  @Event onWatchUpTo: () => void = () => {};
  @Event onOpenDiscussion: () => void = () => {};
  @Event onClose: () => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();

  build() {
    Scroll() {
      Column({ space: 14 }) {
        Row() {
          Column({ space: 3 }) {
            Text(`EP.${this.episode.displayNumber()} · ${this.episode.displayTitle(this.session.settings.titleLanguage)}`)
              .fontSize(17)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
              if (this.subjectTitle.length > 0) {
                Text(this.subjectTitle)
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .constraintSize({ maxWidth: this.session.isContentWide() ? 260 : 160 })
                  .margin({ right: 8, bottom: 2 })
              }
              if (this.episode.airDate.length > 0) {
                Text(`首播 ${this.episode.airDate}`)
                  .fontSize(12)
                  .fontColor($r('app.color.text_tertiary'))
                  .margin({ right: 8, bottom: 2 })
              }
              if (this.episode.duration.length > 0) {
                Text(this.episode.duration)
                  .fontSize(12)
                  .fontColor($r('app.color.text_tertiary'))
                  .margin({ bottom: 2 })
              }
            }
            .width('100%')
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
            SymbolGlyph($r('sys.symbol.xmark'))
              .fontSize(16)
              .fontColor([$r('app.color.text_secondary')])
          }
          .width(34)
          .height(34)
          .onClick(() => {
            this.onClose();
          })
        }
        .width('100%')

        if (this.episode.desc.length > 0) {
          Text(this.episode.desc)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .lineHeight(18)
            .maxLines(3)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .padding(10)
            .backgroundColor($r('app.color.bg_surface_muted'))
            .borderRadius(DesignTokens.RADIUS_SM)
        }

        Button(`看到这里（批量标记至第 ${this.episode.displayNumber()} 话）`, {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.EMPHASIZED
        })
          .width('100%')
          .height(44)
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .onClick(() => {
            this.onWatchUpTo();
          })

        Row({ space: 10 }) {
          Button('看过', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .layoutWeight(1)
            .height(40)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ep_watched_text'))
            .backgroundColor($r('app.color.ep_watched_bg'))
            .onClick(() => {
              this.onSelectStatus(EpisodeStatusCode.WATCHED);
            })

          Button('想看', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .layoutWeight(1)
            .height(40)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ep_queue_text'))
            .backgroundColor($r('app.color.ep_queue_bg'))
            .onClick(() => {
              this.onSelectStatus(EpisodeStatusCode.WISH);
            })

          Button('抛弃', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .layoutWeight(1)
            .height(40)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ep_drop_text'))
            .backgroundColor($r('app.color.ep_drop_bg'))
            .onClick(() => {
              this.onSelectStatus(EpisodeStatusCode.DROPPED);
            })
        }
        .width('100%')

        if (this.showDiscussionAction && this.episode.id > 0) {
          Button(this.episode.commentCount > 0 ? `查看本话讨论帖 (${this.episode.commentCount} 条吐槽)` : '查看本话讨论帖', {
            type: ButtonType.Capsule,
            buttonStyle: ButtonStyleMode.NORMAL
          })
            .width('100%')
            .height(40)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.bgm_blue'))
            .backgroundColor($r('app.color.bgm_blue_soft'))
            .onClick(() => {
              this.onOpenDiscussion();
            })
        }

        Button('撤销当前话状态（恢复未看）', {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.NORMAL
        })
          .width('100%')
          .height(38)
          .fontSize(13)
          .onClick(() => {
            this.onSelectStatus(EpisodeStatusCode.NOT_COLLECTED);
          })
      }
      .width('100%')
      .padding({
        left: 20,
        right: 20,
        top: 18,
        bottom: Math.max(28, this.session.bottomAvoidHeight + 16)
      })
    }
    .width('100%')
    .constraintSize({ maxHeight: '100%' })
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }
}

@ComponentV2
export struct BgmLoadingView {
  @Param message: string = '正在加载 Bangumi 数据…';
  @Local session: AppSessionStore = AppSessionStore.getInstance();

  build() {
    Column({ space: 10 }) {
      LoadingProgress()
        .width(34)
        .height(34)
        .color(this.session.accentColor())
      Text(this.message)
        .fontSize(13)
        .fontColor($r('app.color.text_tertiary'))
    }
    .width('100%')
    .padding({ top: 48, bottom: 48 })
    .alignItems(HorizontalAlign.Center)
    .justifyContent(FlexAlign.Center)
  }
}

@ComponentV2
export struct BgmSectionLoading {
  @Param message: string = '加载中…';
  @Param minHeight: number = 64;
  @Local session: AppSessionStore = AppSessionStore.getInstance();

  build() {
    Row({ space: DesignTokens.SPACE_SM }) {
      LoadingProgress()
        .width(20)
        .height(20)
        .color(this.session.accentColor())
      Text(this.message)
        .fontSize(12)
        .fontColor($r('app.color.text_tertiary'))
    }
    .width('100%')
    .constraintSize({ minHeight: this.minHeight })
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
  }
}

@ComponentV2
export struct BgmErrorView {
  @Param message: string = '网络连接异常';
  @Param actionLabel: string = '重新加载';
  @Event onRetry: () => void = () => {};

  build() {
    Column({ space: 12 }) {
      SymbolGlyph($r('sys.symbol.wifi_slash'))
        .fontSize(34)
        .fontColor([$r('app.color.text_tertiary')])
      Text(this.message)
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
        .textAlign(TextAlign.Center)
        .padding({ left: 24, right: 24 })
      Button(this.actionLabel, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
        .height(38)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .padding({ left: 22, right: 22 })
        .onClick(() => {
          this.onRetry();
        })
    }
    .width('100%')
    .padding({ top: 48, bottom: 48 })
    .alignItems(HorizontalAlign.Center)
    .justifyContent(FlexAlign.Center)
  }
}

@ComponentV2
export struct BgmEmptyView {
  @Param title: string = '暂无内容';
  @Param subtitle: string = '';
  @Param actionLabel: string = '';
  @Event onAction: () => void = () => {};

  build() {
    Column({ space: 10 }) {
      SymbolGlyph($r('sys.symbol.bookmark'))
        .fontSize(34)
        .fontColor([$r('app.color.text_tertiary')])
      Text(this.title)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
      if (this.subtitle.length > 0) {
        Text(this.subtitle)
          .fontSize(13)
          .fontColor($r('app.color.text_tertiary'))
          .textAlign(TextAlign.Center)
          .padding({ left: 28, right: 28 })
      }
      if (this.actionLabel.length > 0) {
        Button(this.actionLabel, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
          .height(38)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .padding({ left: 22, right: 22 })
          .margin({ top: 4 })
          .onClick(() => {
            this.onAction();
          })
      }
    }
    .width('100%')
    .padding({ top: 48, bottom: 48 })
    .alignItems(HorizontalAlign.Center)
    .justifyContent(FlexAlign.Center)
  }
}

@ComponentV2
export struct BgmAppIcon {
  @Param iconSize: number = 48;
  @Param iconRadius: number = 14;

  build() {
    Stack() {
      Image($r('app.media.background'))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Cover)
      Image($r('app.media.foreground'))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Cover)
    }
    .width(this.iconSize)
    .height(this.iconSize)
    .borderRadius(this.iconRadius)
    .clip(true)
  }
}
