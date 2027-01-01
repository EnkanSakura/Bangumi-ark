import { LengthMetrics, SubHeaderV2, SubHeaderV2Title } from '@kit.ArkUI';
import {
  HdsColorPicker,
  HdsColorPickerTabType,
  HdsNavDestination,
  HdsNavDestinationTitleMode
} from '@kit.UIDesignKit';
import { ApiConstants, ChannelMeta, RouteNames, SubjectTypeCode } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import { ContrastEvaluation, ThemeColorPreset, ThemePalette } from '../common/ThemePalette';
import { AppSettings, WebDavConfig } from '../model/AppSettings';
import { CAPSULE_CATEGORY_OPTIONS, normalizeCapsuleCategory } from '../model/BangumiModels';
import { HttpClient, PingResult } from '../utils/HttpClient';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { CacheMetaStats } from '../utils/LocalDatabase';
import { OriginalImageCache } from '../utils/OriginalImageCache';
import { ProxyImageLoader } from '../utils/ProxyImageLoader';
import { QuietStartCheckOutcome, QuietStartUpdateService } from '../utils/QuietStartUpdateService';
import { ResponseCacheStore } from '../utils/ResponseCacheStore';
import { SyncActionResult, WebDavSyncService } from '../utils/WebDavSyncService';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { BASIC_NAV_CATALOG, BasicNavEntry } from '../views/DiscoverTabView';
import { BgmAppIcon, BgmNativeChipBar, BgmNativeSegmentControl } from '../views/components/CommonComponents';

@Builder
export function SettingsPageBuilder() {
  SettingsPage()
}

@ComponentV2
struct SettingsCategoryRow {
  @Param iconRes: Resource = $r('sys.symbol.gearshape');
  @Param title: string = '';
  @Param summary: string = '';
  @Param showColorDot: boolean = false;
  @Param isDanger: boolean = false;
  @Event onTapRow: () => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();

  build() {
    Row({ space: 12 }) {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph(this.iconRes)
          .fontSize(18)
          .fontColor([this.isDanger ? '#E5484D' : this.session.accentStrongColor()])
      }
      .width(36)
      .height(36)
      .borderRadius(10)
      .backgroundColor(this.isDanger ? '#1AE5484D' : this.session.accentSoftColor())

      Column({ space: 3 }) {
        Text(this.title)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.isDanger ? '#E5484D' : $r('app.color.text_primary'))
        if (this.summary.length > 0) {
          Row({ space: 6 }) {
            if (this.showColorDot) {
              Column()
                .width(10)
                .height(10)
                .borderRadius(5)
                .backgroundColor(this.session.accentColor())
            }
            Text(this.summary)
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .alignItems(VerticalAlign.Center)
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(15)
        .fontColor([$r('app.color.text_tertiary')])
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 13, bottom: 13 })
    .onClick(() => {
      this.onTapRow();
    })
  }
}

@ComponentV2
struct SettingsToggleBlock {
  @Param title: string = '';
  @Param desc: string = '';
  @Param isOn: boolean = false;
  @Event onToggle: (val: boolean) => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();

  build() {
    Column({ space: 10 }) {
      Column({ space: 3 }) {
        Text(this.title)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Text(this.desc)
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .lineHeight(18)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Row() {
        Text(this.isOn ? '已开启' : '已关闭')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.isOn ? this.session.accentStrongColor() : $r('app.color.text_secondary'))
        Blank()
        Toggle({ type: ToggleType.Switch, isOn: this.isOn })
          .selectedColor(this.session.accentColor())
          .onChange((val: boolean) => {
            this.onToggle(val);
          })
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 10, bottom: 10 })
      .backgroundColor($r('app.color.bg_surface_muted'))
      .borderRadius(DesignTokens.RADIUS_SM)
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}

@ComponentV2
struct SettingsSegmentBlock {
  @Param title: string = '';
  @Param desc: string = '';
  @Param labels: string[] = [];
  @Param selectedIdx: number = 0;
  @Param trailingBadge: string = '';
  @Event onSelect: (idx: number) => void = () => {};

  build() {
    Column({ space: 10 }) {
      Column({ space: 3 }) {
        Row() {
          Text(this.title)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Blank()
          if (this.trailingBadge.length > 0) {
            Text(this.trailingBadge)
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.bgm_blue'))
          }
        }
        .width('100%')

        if (this.desc.length > 0) {
          Text(this.desc)
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(18)
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      BgmNativeSegmentControl({
        labels: this.labels,
        selectedIndex: this.selectedIdx,
        onSelectIndex: (idx: number) => {
          this.onSelect(idx);
        }
      })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}

function buildCapsuleSettingLabels(): string[] {
  const out: string[] = [];
  for (let i: number = 0; i < CAPSULE_CATEGORY_OPTIONS.length; i++) {
    out.push(CAPSULE_CATEGORY_OPTIONS[i].label);
  }
  return out;
}

@ComponentV2
struct SettingsPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  private readonly capsuleLabels: string[] = buildCapsuleSettingLabels();
  @Local session: AppSessionStore = AppSessionStore.getInstance();

  // Search filter (inspired by czy0729/Bangumi)
  @Local searchKeyword: string = '';

  // Active half-modal sheet category key
  @Local activeSheetKey: string = '';
  @Local showCategorySheet: boolean = false;

  // Token binding draft
  @Local tokenDraft: string = '';
  @Local isBindingToken: boolean = false;
  @Local tokenError: string = '';

  // Proxy draft (default 127.0.0.1:7890, no debug presets)
  @Local proxyHostDraft: string = ApiConstants.DEFAULT_PROXY_HOST;
  @Local proxyPortDraft: string = `${ApiConstants.DEFAULT_PROXY_PORT}`;

  // Rakuen blocked keyword draft
  @Local blockWordDraft: string = '';

  // Custom Hex theme color draft
  @Local customHexDraft: string = ThemePalette.DEFAULT_CUSTOM_HEX;

  // Discover basic nav grid editor selection
  @Local selectedBasicNavKey: string = '';

  // Cache stats
  @Local cachedImageCount: number = 0;
  @Local cachedImageKb: number = 0;
  @Local cachedImageDiskCount: number = 0;
  @Local cachedImageDiskKb: number = 0;
  @Local cachedOrigImageCount: number = 0;
  @Local cachedOrigImageKb: number = 0;
  @Local cachedApiCount: number = 0;
  @Local cachedApiFileCount: number = 0;
  @Local cachedApiKb: number = 0;
  @Local cachedSearchCount: number = 0;

  // JSON Backup draft
  @Local backupJsonText: string = '';

  // WebDAV config draft
  @Local webDavUrlDraft: string = '';
  @Local webDavUserDraft: string = '';
  @Local webDavPassDraft: string = '';
  @Local webDavFileDraft: string = 'bangumi_hmos_backup.json';
  @Local webDavBusy: boolean = false;
  @Local webDavStatusMsg: string = '';

  // Network diagnostics
  @Local isDiagnosing: boolean = false;
  @Local apiPingText: string = '';
  @Local apiPingOk: boolean = false;
  @Local webPingText: string = '';
  @Local webPingOk: boolean = false;
  @Local isCheckingUpdate: boolean = false;
  @Local updateCheckStatusText: string = '';
  @Local updateCheckIsAccent: boolean = false;

  aboutToAppear(): void {
    this.syncDraftsFromStore();
  }

  aboutToDisappear(): void {
    QuietStartUpdateService.cancelManual();
  }

  private syncDraftsFromStore(): void {
    this.proxyHostDraft = this.session.settings.proxyHost;
    this.proxyPortDraft = `${this.session.settings.proxyPort}`;
    this.customHexDraft = this.session.settings.customThemeHex;
    const dav: WebDavConfig = this.session.loadWebDavConfig();
    this.webDavUrlDraft = dav.serverUrl;
    this.webDavUserDraft = dav.username;
    this.webDavPassDraft = dav.password;
    this.webDavFileDraft = dav.fileName;
    this.refreshCacheStats();
  }

  private refreshCacheStats(): void {
    this.cachedImageCount = ProxyImageLoader.getCacheCount();
    this.cachedImageKb = ProxyImageLoader.getEstimatedCacheKb();
    this.cachedApiCount = HttpClient.getApiCacheCount();
    Promise.all([
      ProxyImageLoader.getDiskCacheCountAsync(),
      ProxyImageLoader.getDiskCacheKbAsync(),
      OriginalImageCache.getStatsAsync(),
      ResponseCacheStore.getEntryCountAsync(),
      ResponseCacheStore.getTotalSizeKbAsync(),
      this.session.getSearchHistoryCountAsync()
    ]).then((vals: [number, number, CacheMetaStats, number, number, number]) => {
      this.cachedImageDiskCount = vals[0];
      this.cachedImageDiskKb = vals[1];
      this.cachedOrigImageCount = vals[2].entryCount;
      this.cachedOrigImageKb = Math.round(vals[2].totalBytes / 1024);
      this.cachedApiFileCount = vals[3];
      this.cachedApiKb = vals[4];
      this.cachedSearchCount = vals[5];
    }).catch(() => {
      // Ignore stats query failure
    });
  }

  private formatStorageSize(kb: number): string {
    if (kb >= 1024) {
      return `${(kb / 1024).toFixed(1)} MB`;
    }
    return `${kb} KB`;
  }

  private showToast(msg: string): void {
    if (msg.length === 0) {
      return;
    }
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
    } catch (e) {
      // Ignore if context detached
    }
  }

  private pageMargin(): number {
    return DesignTokens.pageMargin(this.session.contentBreakpoint);
  }

  private openSheet(sheetKey: string): void {
    this.activeSheetKey = sheetKey;
    if (sheetKey === 'media_cache') {
      this.refreshCacheStats();
    }
    this.showCategorySheet = true;
  }

  private sheetTitle(): string {
    if (this.activeSheetKey === 'theme') {
      return '外观与主题色';
    }
    if (this.activeSheetKey === 'ui') {
      return '界面与交互';
    }
    if (this.activeSheetKey === 'language') {
      return '文字、阅读与时间';
    }
    if (this.activeSheetKey === 'filter') {
      return 'NSFW 过滤与屏蔽词';
    }
    if (this.activeSheetKey === 'discover') {
      return '发现与频道';
    }
    if (this.activeSheetKey === 'subject') {
      return '条目详情页';
    }
    if (this.activeSheetKey === 'capsule') {
      return '时间胶囊';
    }
    if (this.activeSheetKey === 'progress') {
      return '追番进度格子';
    }
    if (this.activeSheetKey === 'rakuen') {
      return '超展开社区';
    }
    if (this.activeSheetKey === 'startup') {
      return '启动默认页签';
    }
    if (this.activeSheetKey === 'network') {
      return '网络代理与数据源';
    }
    if (this.activeSheetKey === 'media_cache') {
      return '图片清晰度与缓存';
    }
    if (this.activeSheetKey === 'token') {
      return 'Bangumi Access Token';
    }
    if (this.activeSheetKey === 'sync') {
      return 'JSON 备份与 WebDAV 云同步';
    }
    if (this.activeSheetKey === 'danger') {
      return '清除本地个人数据';
    }
    if (this.activeSheetKey === 'about') {
      return '关于 BangumiArk';
    }
    return '应用设置';
  }

  private matchesFilter(keywords: string): boolean {
    const q: string = this.searchKeyword.trim().toLowerCase();
    if (q.length === 0) {
      return true;
    }
    return keywords.toLowerCase().includes(q);
  }

  // ---- Summary helpers for overview list ----
  private colorModeSummary(): string {
    const mode: string = this.session.settings.colorMode;
    const modeLabel: string = mode === 'dark' ? '深色模式' : (mode === 'light' ? '浅色模式' : '跟随系统');
    const preset: ThemeColorPreset = ThemePalette.resolvePreset(
      this.session.settings.themeColorKey,
      this.session.settings.customThemeHex
    );
    return `${modeLabel} · ${preset.name}`;
  }

  private materialSummary(): string {
    const m: string = this.session.settings.materialStyle;
    if (m === 'ultra_thin') {
      return '超薄';
    }
    if (m === 'regular') {
      return '标准';
    }
    if (m === 'off') {
      return '关闭';
    }
    return '轻薄';
  }

  private densitySummary(): string {
    const d: string = this.session.settings.densityMode;
    if (d === 'compact') {
      return '紧凑';
    }
    if (d === 'comfortable') {
      return '舒适大字';
    }
    return '标准';
  }

  private languageSummary(): string {
    const lang: string = this.session.settings.titleLanguage;
    if (lang === 'original') {
      return '优先原名';
    }
    if (lang === 'bilingual') {
      return '双语显示';
    }
    return '优先中文';
  }

  private defaultTabSummary(): string {
    const labels: string[] = ['发现', '时间胶囊', '进度', '超展开', '时光机'];
    const idx: number = this.session.settings.defaultTabIndex;
    return idx >= 0 && idx < labels.length ? labels[idx] : '发现';
  }

  private rankCategorySummary(): string {
    return SubjectTypeCode.label(this.session.settings.defaultRankSubjectType);
  }

  private capsuleTypeSummary(): string {
    const k: string = normalizeCapsuleCategory(this.session.settings.defaultCapsuleType);
    for (let i: number = 0; i < CAPSULE_CATEGORY_OPTIONS.length; i++) {
      if (CAPSULE_CATEGORY_OPTIONS[i].key === k) {
        return CAPSULE_CATEGORY_OPTIONS[i].label;
      }
    }
    return '全部';
  }

  private rakuenChannelSummary(): string {
    const k: string = this.session.settings.defaultRakuenFilter;
    if (k === 'group') {
      return '小组';
    }
    if (k === 'subject') {
      return '条目';
    }
    if (k === 'ep') {
      return '章节';
    }
    if (k === 'mono') {
      return '人物';
    }
    return '全部';
  }

  private episodeTapSummary(): string {
    const a: string = this.session.settings.episodeTapAction;
    if (a === 'sheet') {
      return '弹出操作面板';
    }
    if (a === 'preview') {
      return '仅预览信息';
    }
    return '直接点亮看过';
  }

  private imageQualitySummary(): string {
    const q: string = this.session.settings.imageQuality;
    if (q === 'high') {
      return '始终高清';
    }
    if (q === 'medium') {
      return '省流中图';
    }
    return 'Wi-Fi 自动高清';
  }

  // ---- Segment index converters ----
  private colorModeIndex(): number {
    const m: string = this.session.settings.colorMode;
    if (m === 'light') {
      return 1;
    }
    if (m === 'dark') {
      return 2;
    }
    return 0;
  }

  private materialStyleIndex(): number {
    const m: string = this.session.settings.materialStyle;
    if (m === 'ultra_thin') {
      return 0;
    }
    if (m === 'thin') {
      return 1;
    }
    if (m === 'regular') {
      return 2;
    }
    return 3;
  }

  private densityIndex(): number {
    const d: string = this.session.settings.densityMode;
    if (d === 'compact') {
      return 0;
    }
    if (d === 'comfortable') {
      return 2;
    }
    return 1;
  }

  private languageIndex(): number {
    const lang: string = this.session.settings.titleLanguage;
    if (lang === 'original') {
      return 1;
    }
    if (lang === 'bilingual') {
      return 2;
    }
    return 0;
  }

  private domainIndex(): number {
    const d: string = this.session.settings.siteDomain;
    if (d === 'bangumi.tv') {
      return 1;
    }
    if (d === 'chii.in') {
      return 2;
    }
    return 0;
  }

  private rankTypeIndex(): number {
    const codes: number[] = [
      SubjectTypeCode.ANIME,
      SubjectTypeCode.BOOK,
      SubjectTypeCode.GAME,
      SubjectTypeCode.MUSIC,
      SubjectTypeCode.REAL
    ];
    const idx: number = codes.indexOf(this.session.settings.defaultRankSubjectType);
    return idx >= 0 ? idx : 0;
  }

  private capsuleTypeIndex(): number {
    const k: string = normalizeCapsuleCategory(this.session.settings.defaultCapsuleType);
    for (let i: number = 0; i < CAPSULE_CATEGORY_OPTIONS.length; i++) {
      if (CAPSULE_CATEGORY_OPTIONS[i].key === k) {
        return i;
      }
    }
    return 0;
  }

  private rakuenChannelIndex(): number {
    const keys: string[] = ['all', 'group', 'subject', 'ep', 'mono'];
    const idx: number = keys.indexOf(this.session.settings.defaultRakuenFilter);
    return idx >= 0 ? idx : 0;
  }

  private episodeTapIndex(): number {
    const keys: string[] = ['toggle', 'sheet', 'preview'];
    const idx: number = keys.indexOf(this.session.settings.episodeTapAction);
    return idx >= 0 ? idx : 0;
  }

  private imageQualityIndex(): number {
    const keys: string[] = ['auto', 'high', 'medium'];
    const idx: number = keys.indexOf(this.session.settings.imageQuality);
    return idx >= 0 ? idx : 0;
  }

  private customContrastEval(): ContrastEvaluation {
    return ThemePalette.evaluateContrast(this.customHexDraft);
  }

  private async handleApplyCustomHex(): Promise<void> {
    const evalRes: ContrastEvaluation = this.customContrastEval();
    if (!evalRes.isValid) {
      this.showToast(evalRes.summaryText);
      return;
    }
    this.customHexDraft = evalRes.normalizedHex;
    this.session.settings.customThemeHex = evalRes.normalizedHex;
    this.session.settings.themeColorKey = ThemePalette.CUSTOM_KEY;
    this.session.settings.addFavoriteColor(evalRes.normalizedHex);
    await this.session.saveSettings();
    ImmersiveHelper.triggerLightHaptic(this.session.settings.enableGridHaptic);
    this.showToast(`已应用并收藏自定义主题色：${evalRes.normalizedHex}`);
  }

  private async handleQuickPickHex(hex: string, nameHint: string): Promise<void> {
    const norm: string = ThemePalette.normalizeHex(hex);
    if (norm.length !== 7) {
      return;
    }
    this.customHexDraft = norm;
    this.session.settings.customThemeHex = norm;
    this.session.settings.themeColorKey = ThemePalette.CUSTOM_KEY;
    this.session.settings.addFavoriteColor(norm);
    await this.session.saveSettings();
    ImmersiveHelper.triggerLightHaptic(this.session.settings.enableGridHaptic);
    this.showToast(`已应用${nameHint}：${norm}`);
  }

  private handleResetCustomHex(): void {
    this.customHexDraft = this.session.settings.customThemeHex;
    this.showToast('已重置为当前主题色');
  }

  private async handleClearFavoriteHex(): Promise<void> {
    this.session.settings.clearFavoriteColors();
    await this.session.saveSettings();
    this.showToast('已清空历史自定义主题色');
  }

  private async handleRemoveFavoriteHex(hex: string): Promise<void> {
    this.session.settings.removeFavoriteColor(hex);
    await this.session.saveSettings();
    this.showToast(`已移除收藏色 ${hex}`);
  }

  private isCustomHexDirty(): boolean {
    const evalRes: ContrastEvaluation = this.customContrastEval();
    if (!evalRes.isValid) {
      return false;
    }
    return evalRes.normalizedHex !== ThemePalette.normalizeHex(this.session.settings.customThemeHex);
  }

  private findBasicNavEntry(key: string): BasicNavEntry | null {
    for (let i: number = 0; i < BASIC_NAV_CATALOG.length; i++) {
      if (BASIC_NAV_CATALOG[i].key === key) {
        return BASIC_NAV_CATALOG[i];
      }
    }
    return null;
  }

  private activeBasicNavEntries(): BasicNavEntry[] {
    const keys: string[] = this.session.settings.activeOrderedBasicNav();
    const out: BasicNavEntry[] = [];
    for (let i: number = 0; i < keys.length; i++) {
      const e: BasicNavEntry | null = this.findBasicNavEntry(keys[i]);
      if (e !== null) {
        out.push(e);
      }
    }
    return out;
  }

  private hiddenBasicNavEntries(): BasicNavEntry[] {
    const keys: string[] = this.session.settings.hiddenOrderedBasicNav();
    const out: BasicNavEntry[] = [];
    for (let i: number = 0; i < keys.length; i++) {
      const e: BasicNavEntry | null = this.findBasicNavEntry(keys[i]);
      if (e !== null) {
        out.push(e);
      }
    }
    return out;
  }

  private selectedBasicNavIndex(): number {
    if (this.selectedBasicNavKey.length === 0) {
      return -1;
    }
    return this.session.settings.activeOrderedBasicNav().indexOf(this.selectedBasicNavKey);
  }

  private basicNavPreviewHeight(): number {
    const cols: number = this.session.settings.discoverBasicNavColumns === 4 ? 4 : 5;
    const rows: number = Math.max(1, Math.ceil(this.activeBasicNavEntries().length / cols));
    return rows * 76 + Math.max(0, rows - 1) * 8;
  }

  private subjectSectionLabel(key: string): string {
    if (key === 'characters') {
      return '角色';
    }
    if (key === 'staff') {
      return '制作人员';
    }
    if (key === 'anitabi') {
      return '取景地标 (Anitabi)';
    }
    if (key === 'relations') {
      return '关联条目';
    }
    if (key === 'blogs') {
      return '日志影评';
    }
    if (key === 'topics') {
      return '讨论帖子';
    }
    if (key === 'comments') {
      return '吐槽短评';
    }
    return key;
  }

  private readerFontIndex(): number {
    const scales: number[] = [0.9, 1.0, 1.12, 1.25];
    const idx: number = scales.indexOf(this.session.settings.readerFontScale);
    return idx >= 0 ? idx : 1;
  }

  private summaryLinesIndex(): number {
    const opts: number[] = [3, 5, 8];
    const idx: number = opts.indexOf(this.session.settings.subjectSummaryLines);
    return idx >= 0 ? idx : 1;
  }

  private blogPreviewIndex(): number {
    const opts: number[] = [2, 3, 5];
    const idx: number = opts.indexOf(this.session.settings.subjectBlogPreviewCount);
    return idx >= 0 ? idx : 1;
  }

  private topicPreviewIndex(): number {
    const opts: number[] = [2, 4, 6];
    const idx: number = opts.indexOf(this.session.settings.subjectTopicPreviewCount);
    return idx >= 0 ? idx : 1;
  }

  private commentPreviewIndex(): number {
    const opts: number[] = [2, 4, 6];
    const idx: number = opts.indexOf(this.session.settings.subjectCommentPreviewCount);
    return idx >= 0 ? idx : 1;
  }

  private connectTimeoutIndex(): number {
    const opts: number[] = [10, 15, 30];
    const idx: number = opts.indexOf(this.session.settings.connectTimeoutSec);
    return idx >= 0 ? idx : 1;
  }

  private readTimeoutIndex(): number {
    const opts: number[] = [15, 20, 40];
    const idx: number = opts.indexOf(this.session.settings.readTimeoutSec);
    return idx >= 0 ? idx : 1;
  }

  private cacheFreshIndex(): number {
    const opts: number[] = [0, 15, 60, 360];
    const idx: number = opts.indexOf(this.session.settings.cacheFreshMinutes);
    return idx >= 0 ? idx : 0;
  }

  private subjectDetailSummary(): string {
    const openMode: string = this.session.settings.subjectPostOpenMode === 'page' ? '独立页' : '半模态';
    const enabledCount: number = this.session.settings.subjectEnabledSections.length;
    return `已显 ${enabledCount}/${AppSettings.DEFAULT_SUBJECT_SECTION_KEYS.length} 块 · 帖/志：${openMode}`;
  }

  private async handleExportSettingsOnly(): Promise<void> {
    const jsonStr: string = this.session.exportSettingsOnlyJson();
    this.backupJsonText = jsonStr;
    const copied: boolean = await WebDavSyncService.copyTextToClipboard(jsonStr);
    const savedPath: string = WebDavSyncService.saveSandboxBackupFile(jsonStr);
    if (copied && savedPath.length > 0) {
      this.showToast('仅设置 JSON 已复制并保存至沙箱（不含进度/Token）');
    } else if (copied) {
      this.showToast('仅设置 JSON 已复制到剪贴板');
    } else {
      this.showToast('已生成仅设置 JSON，可在下方复制');
    }
  }

  private featuredCountModeIndex(): number {
    const keys: string[] = ['auto', '6', '10', '15'];
    const idx: number = keys.indexOf(this.session.settings.discoverFeaturedCountMode);
    return idx >= 0 ? idx : 0;
  }

  private discoverSummary(): string {
    const countText: string = this.session.settings.discoverFeaturedCountMode === 'auto'
      ? '自动 6/10/15'
      : `前 ${this.session.settings.discoverFeaturedCountMode} 条`;
    return `${this.session.settings.showBasicFunctionNav ? '含基本功能' : '隐藏基本功能'} · ${countText}`;
  }

  // ---- Action Handlers ----
  private async handleBindToken(): Promise<void> {
    this.isBindingToken = true;
    this.tokenError = '';
    const err: string = await this.session.loginWithToken(this.tokenDraft);
    this.isBindingToken = false;
    if (err.length > 0) {
      this.tokenError = err;
      return;
    }
    this.tokenDraft = '';
    this.showToast(`已绑定账号：${this.session.currentUser.displayName()}`);
  }

  private async handleLogout(): Promise<void> {
    await this.session.logout();
    this.showToast('已解除 Token 绑定，切换回本地追番模式');
  }

  private async handleSaveProxy(): Promise<void> {
    const host: string = this.proxyHostDraft.trim().length > 0
      ? this.proxyHostDraft.trim()
      : ApiConstants.DEFAULT_PROXY_HOST;
    const parsedPort: number = Number.parseInt(this.proxyPortDraft.trim(), 10);
    const port: number = (!Number.isNaN(parsedPort) && parsedPort > 0 && parsedPort <= 65535)
      ? parsedPort
      : ApiConstants.DEFAULT_PROXY_PORT;
    this.proxyHostDraft = host;
    this.proxyPortDraft = `${port}`;
    this.session.settings.proxyHost = host;
    this.session.settings.proxyPort = port;
    await this.session.saveSettings();
    this.showToast(this.session.settings.proxyEnabled ? `代理已保存：${host}:${port}` : '代理配置已保存（当前未启用）');
  }

  private async handleAddBlockWord(): Promise<void> {
    const kw: string = this.blockWordDraft.trim();
    if (kw.length === 0) {
      return;
    }
    if (this.session.settings.rakuenBlockedKeywords.indexOf(kw) >= 0) {
      this.blockWordDraft = '';
      this.showToast('该关键词已在屏蔽列表中');
      return;
    }
    const next: string[] = [];
    for (let i: number = 0; i < this.session.settings.rakuenBlockedKeywords.length; i++) {
      next.push(this.session.settings.rakuenBlockedKeywords[i]);
    }
    next.push(kw);
    this.session.settings.rakuenBlockedKeywords = next;
    this.blockWordDraft = '';
    await this.session.saveSettings();
    this.showToast(`已屏蔽关键词「${kw}」`);
  }

  private async handleRemoveBlockWord(target: string): Promise<void> {
    const next: string[] = [];
    for (let i: number = 0; i < this.session.settings.rakuenBlockedKeywords.length; i++) {
      if (this.session.settings.rakuenBlockedKeywords[i] !== target) {
        next.push(this.session.settings.rakuenBlockedKeywords[i]);
      }
    }
    this.session.settings.rakuenBlockedKeywords = next;
    await this.session.saveSettings();
  }

  private async handleExportBackup(): Promise<void> {
    const jsonStr: string = await this.session.exportBackupJsonAsync();
    this.backupJsonText = jsonStr;
    const copied: boolean = await WebDavSyncService.copyTextToClipboard(jsonStr);
    const savedPath: string = WebDavSyncService.saveSandboxBackupFile(jsonStr);
    if (copied && savedPath.length > 0) {
      this.showToast('备份 JSON 已复制并保存至本机沙箱');
    } else if (copied) {
      this.showToast('备份 JSON 已复制到剪贴板');
    } else if (savedPath.length > 0) {
      this.showToast('备份 JSON 已保存至应用沙箱文件');
    } else {
      this.showToast('已生成 JSON 备份，可在下方复制');
    }
  }

  private async handleImportBackup(): Promise<void> {
    let source: string = this.backupJsonText.trim();
    if (source.length === 0) {
      source = WebDavSyncService.readSandboxBackupFile().trim();
    }
    if (source.length === 0) {
      this.showToast('请先在下方文本框粘贴 JSON 备份内容');
      return;
    }
    const err: string = await this.session.importBackupJson(source);
    if (err.length > 0) {
      this.showToast(err);
      return;
    }
    this.syncDraftsFromStore();
    this.showToast('已从 JSON 备份恢复应用设置与追番进度');
  }

  private buildDraftWebDavConfig(): WebDavConfig {
    const cfg: WebDavConfig = new WebDavConfig();
    cfg.serverUrl = this.webDavUrlDraft.trim();
    cfg.username = this.webDavUserDraft.trim();
    cfg.password = this.webDavPassDraft;
    cfg.fileName = this.webDavFileDraft.trim().length > 0
      ? this.webDavFileDraft.trim()
      : 'bangumi_hmos_backup.json';
    return cfg;
  }

  private async handleSaveWebDavConfig(): Promise<void> {
    const cfg: WebDavConfig = this.buildDraftWebDavConfig();
    await this.session.saveWebDavConfig(cfg);
    this.webDavStatusMsg = 'WebDAV 配置已保存到本机';
    this.showToast('WebDAV 配置已保存');
  }

  private async handleTestWebDav(): Promise<void> {
    const cfg: WebDavConfig = this.buildDraftWebDavConfig();
    await this.session.saveWebDavConfig(cfg);
    this.webDavBusy = true;
    this.webDavStatusMsg = '正在测试 WebDAV 连接…';
    const res: SyncActionResult = await WebDavSyncService.testConnection(cfg);
    this.webDavBusy = false;
    this.webDavStatusMsg = res.message;
    this.showToast(res.message);
  }

  private async handleUploadWebDav(): Promise<void> {
    const cfg: WebDavConfig = this.buildDraftWebDavConfig();
    await this.session.saveWebDavConfig(cfg);
    this.webDavBusy = true;
    this.webDavStatusMsg = '正在上传应用配置与追番备份…';
    const jsonStr: string = await this.session.exportBackupJsonAsync();
    const res: SyncActionResult = await WebDavSyncService.uploadBackup(cfg, jsonStr);
    this.webDavBusy = false;
    this.webDavStatusMsg = res.message;
    this.showToast(res.message);
  }

  private async handleDownloadWebDav(): Promise<void> {
    const cfg: WebDavConfig = this.buildDraftWebDavConfig();
    await this.session.saveWebDavConfig(cfg);
    this.webDavBusy = true;
    this.webDavStatusMsg = '正在拉取云端备份…';
    const res: SyncActionResult = await WebDavSyncService.downloadBackup(cfg);
    this.webDavBusy = false;
    if (!res.ok) {
      this.webDavStatusMsg = res.message;
      this.showToast(res.message);
      return;
    }
    const importErr: string = await this.session.importBackupJson(res.data);
    if (importErr.length > 0) {
      this.webDavStatusMsg = importErr;
      this.showToast(importErr);
      return;
    }
    this.syncDraftsFromStore();
    this.webDavStatusMsg = '已从 WebDAV 恢复应用配置与本地追番进度';
    this.showToast(this.webDavStatusMsg);
  }

  private async handleRunDiagnostics(): Promise<void> {
    this.isDiagnosing = true;
    this.apiPingText = '检测中…';
    this.webPingText = '检测中…';
    const apiUrl: string = `${ApiConstants.API_BASE}/calendar`;
    const webUrl: string = `${this.session.settings.webBaseUrl()}/rakuen/topiclist`;
    const results: PingResult[] = await Promise.all([
      HttpClient.pingUrl('Bangumi Open API', apiUrl),
      HttpClient.pingUrl('Bangumi 主站', webUrl)
    ]);
    const apiRes: PingResult = results[0];
    const webRes: PingResult = results[1];
    this.apiPingOk = apiRes.ok;
    this.webPingOk = webRes.ok;
    this.apiPingText = apiRes.ok ? `连通正常 · ${apiRes.latencyMs} ms` : `${apiRes.message} (${apiRes.latencyMs} ms)`;
    this.webPingText = webRes.ok ? `连通正常 · ${webRes.latencyMs} ms` : `${webRes.message} (${webRes.latencyMs} ms)`;
    this.isDiagnosing = false;
  }

  // ---- Sheet Detail Panels (Strictly Separated Label Row & Control Row) ----
  @Builder
  private buildThemeSheetBody() {
    Column({ space: 20 }) {
      SettingsSegmentBlock({
        title: '外观深浅色模式',
        desc: '支持随时在浅色、深色与跟随系统之间无重启实时切换',
        labels: ['跟随系统', '浅色模式', '深色模式'],
        selectedIdx: this.colorModeIndex(),
        onSelect: (idx: number) => {
          const modes: string[] = ['system', 'light', 'dark'];
          this.session.settings.colorMode = modes[idx] ?? 'system';
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      // Immersive material moved BEFORE theme color (二.1.A)
      SettingsSegmentBlock({
        title: '沉浸光感样式档位',
        desc: '控制标题栏、底部悬浮页签、右滑模糊浮层与半模态弹窗的系统光感通透度',
        labels: ['超薄', '轻薄', '标准', '关闭'],
        selectedIdx: this.materialStyleIndex(),
        trailingBadge: ImmersiveHelper.isImmersiveSupported() ? '硬件已支持' : '自动兼容',
        onSelect: (idx: number) => {
          const styles: string[] = ['ultra_thin', 'thin', 'regular', 'off'];
          this.session.settings.materialStyle = styles[idx] ?? 'thin';
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      // Theme Color Picker (Label Row -> Swatch Grid Row)
      Column({ space: 12 }) {
        Column({ space: 3 }) {
          Text('应用主题色')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text(`当前使用：${ThemePalette.resolvePreset(this.session.settings.themeColorKey, this.session.settings.customThemeHex).name}（基于原生 WithTheme 实时全局换肤）`)
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(18)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Grid() {
          ForEach(ThemePalette.PRESETS, (preset: ThemeColorPreset) => {
            GridItem() {
              Column({ space: 6 }) {
                Stack({ alignContent: Alignment.Center }) {
                  Column()
                    .width(34)
                    .height(34)
                    .borderRadius(17)
                    .backgroundColor(this.session.isEffectiveDarkMode() ? preset.darkPrimary : preset.lightPrimary)
                  if (this.session.settings.themeColorKey === preset.key) {
                    SymbolGlyph($r('sys.symbol.checkmark'))
                      .fontSize(16)
                      .fontWeight(FontWeight.Bold)
                      .fontColor([Color.White])
                  }
                }

                Text(preset.name)
                  .fontSize(11)
                  .fontWeight(this.session.settings.themeColorKey === preset.key ? FontWeight.Bold : FontWeight.Regular)
                  .fontColor(this.session.settings.themeColorKey === preset.key
                    ? this.session.accentStrongColor()
                    : $r('app.color.text_secondary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .width('100%')
              .padding({ top: 10, bottom: 10, left: 4, right: 4 })
              .backgroundColor(this.session.settings.themeColorKey === preset.key
                ? this.session.accentSoftColor()
                : $r('app.color.bg_surface_muted'))
              .borderRadius(DesignTokens.RADIUS_SM)
              .border({
                width: this.session.settings.themeColorKey === preset.key ? 1.2 : 0,
                color: this.session.accentColor()
              })
              .alignItems(HorizontalAlign.Center)
              .onClick(() => {
                ImmersiveHelper.triggerLightHaptic(this.session.settings.enableGridHaptic);
                this.session.settings.themeColorKey = preset.key;
                this.session.saveSettings();
                this.showToast(`已切换主题色：${preset.name}`);
              })
            }
          }, (preset: ThemeColorPreset) => `tp_${preset.key}`)
        }
        .columnsTemplate('1fr 1fr 1fr 1fr')
        .columnsGap(8)
        .rowsGap(8)
        .width('100%')
        .height(164)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      // Unified Custom Hex + Native HdsColorPicker (Draft preview + explicit Confirm/Reset, 二.2.A)
      Column({ space: 10 }) {
        Column({ space: 3 }) {
          Row({ space: 8 }) {
            Text('自定义十六进制主题色')
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
            if (this.isCustomHexDirty()) {
              Text('待确认修改')
                .fontSize(10)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.session.accentStrongColor())
                .backgroundColor(this.session.accentSoftColor())
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .borderRadius(DesignTokens.RADIUS_PILL)
            }
          }
          Text('通过手输色值或系统原生调色器预览，点击「确认应用主题色」后生效并收藏')
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(18)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        if (this.customContrastEval().isValid) {
          Column({ space: 8 }) {
            Row({ space: 10 }) {
              Column()
                .width(28)
                .height(28)
                .borderRadius(14)
                .backgroundColor(this.customContrastEval().normalizedHex)
                .border({ width: 1, color: $r('app.color.border_subtle') })
              Column({ space: 2 }) {
                Text(`${this.customContrastEval().normalizedHex} · ${this.customContrastEval().level}`)
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                Text(this.customContrastEval().summaryText)
                  .fontSize(11)
                  .fontColor(this.customContrastEval().level === 'WARN' ? '#D97706' : '#2EB872')
                  .maxLines(2)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            Flex({
              wrap: FlexWrap.Wrap,
              space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(6) }
            }) {
              Text(`校准浅底 ${this.customContrastEval().calibratedLightOnWhite.toFixed(1)}:1`)
                .fontSize(11)
                .fontColor(ThemePalette.buildCustomPreset(this.customContrastEval().normalizedHex).lightStrong)
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .backgroundColor('#FFFFFF')
                .borderRadius(6)
              Text(`校准深底 ${this.customContrastEval().calibratedDarkOnDark.toFixed(1)}:1`)
                .fontSize(11)
                .fontColor(ThemePalette.buildCustomPreset(this.customContrastEval().normalizedHex).darkStrong)
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .backgroundColor('#1D1E20')
                .borderRadius(6)
              Text(`白字按钮 ${this.customContrastEval().rawWhiteOnAccent.toFixed(1)}:1`)
                .fontSize(11)
                .fontColor(Color.White)
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .backgroundColor(ThemePalette.buildCustomPreset(this.customContrastEval().normalizedHex).lightPrimary)
                .borderRadius(6)
            }
            .width('100%')
          }
          .width('100%')
          .padding(12)
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
        } else {
          Text(this.customContrastEval().summaryText)
            .fontSize(12)
            .fontColor('#E5484D')
            .width('100%')
        }

        TextInput({ placeholder: '输入十六进制色值，如 #7B5CE6', text: this.customHexDraft })
          .width('100%')
          .height(42)
          .maxLength(9)
          .fontSize(14)
          .fontColor($r('app.color.text_primary'))
          .placeholderColor($r('app.color.text_tertiary'))
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .onChange((val: string) => {
            this.customHexDraft = val;
          })

        // Native API 26 HdsColorPicker writes to draft only; user clicks Confirm to apply
        Row() {
          Column({ space: 2 }) {
            Text('系统原生调色器 (HdsColorPicker)')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
            Text('网格、光谱与滑块选色先进入预览，确认后全局换肤')
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          HdsColorPicker({
            initialColor: this.customContrastEval().isValid
              ? this.customContrastEval().normalizedHex
              : this.session.settings.customThemeHex,
            initialFavoriteColors: this.session.settings.favoriteCustomColors.slice(),
            options: {
              circleRadius: 16,
              tabs: [HdsColorPickerTabType.GRID, HdsColorPickerTabType.SPECTRUM, HdsColorPickerTabType.SLIDERS]
            },
            onColorSelected: (selected: string) => {
              const norm: string = ThemePalette.normalizeHex(selected);
              if (norm.length === 7) {
                this.customHexDraft = norm;
              }
            },
            onFavoriteColorsUpdate: (favList: Array<string>) => {
              const next: string[] = [];
              for (let i: number = 0; i < favList.length && next.length < 12; i++) {
                const n: string = ThemePalette.normalizeHex(favList[i]);
                if (n.length === 7 && next.indexOf(n) < 0) {
                  next.push(n);
                }
              }
              this.session.settings.favoriteCustomColors = next;
              this.session.saveSettings();
            }
          })
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface_muted'))
        .borderRadius(DesignTokens.RADIUS_SM)
        .alignItems(VerticalAlign.Center)

        Row({ space: 10 }) {
          Button('重置为当前', {
            type: ButtonType.Capsule,
            buttonStyle: ButtonStyleMode.NORMAL
          })
            .layoutWeight(1)
            .height(40)
            .fontSize(14)
            .enabled(this.isCustomHexDirty())
            .onClick(() => {
              this.handleResetCustomHex();
            })

          Button('确认应用主题色', {
            type: ButtonType.Capsule,
            buttonStyle: ButtonStyleMode.EMPHASIZED
          })
            .layoutWeight(1.5)
            .height(40)
            .fontSize(14)
            .backgroundColor(this.session.accentColor())
            .enabled(this.customContrastEval().isValid)
            .onClick(() => {
              this.handleApplyCustomHex();
            })
        }
        .width('100%')

        // Favorite Custom Hex Colors + Clear All (2c)
        if (this.session.settings.favoriteCustomColors.length > 0) {
          Column({ space: 8 }) {
            Row() {
              Text(`历史自定义色收藏 (${this.session.settings.favoriteCustomColors.length})`)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Blank()
              Text('一键清空')
                .fontSize(12)
                .fontColor('#E5484D')
                .padding({ left: 8, right: 4, top: 2, bottom: 2 })
                .onClick(() => {
                  this.handleClearFavoriteHex();
                })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.session.settings.favoriteCustomColors, (favHex: string) => {
                Row({ space: 6 }) {
                  Column()
                    .width(14)
                    .height(14)
                    .borderRadius(7)
                    .backgroundColor(favHex)
                  Text(favHex)
                    .fontSize(11)
                    .fontColor($r('app.color.text_primary'))
                    .onClick(() => {
                      this.handleQuickPickHex(favHex, '收藏主题色');
                    })
                  SymbolGlyph($r('sys.symbol.xmark'))
                    .fontSize(11)
                    .fontColor([$r('app.color.text_tertiary')])
                    .onClick(() => {
                      this.handleRemoveFavoriteHex(favHex);
                    })
                }
                .padding({ left: 8, right: 8, top: 6, bottom: 6 })
                .backgroundColor($r('app.color.bg_surface_muted'))
                .borderRadius(DesignTokens.RADIUS_PILL)
                .margin({ right: 8, bottom: 8 })
                .alignItems(VerticalAlign.Center)
              }, (favHex: string) => `favhex_${favHex}`)
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
  }

  @Builder
  private buildUiSheetBody() {
    Column({ space: 20 }) {
      SettingsToggleBlock({
        title: '下滑自动隐藏底栏与标签栏',
        desc: '向下滑动浏览列表时自动收起悬浮底部页签与筛选标签栏，上滑自动恢复',
        isOn: this.session.settings.autoHideBarsOnScroll,
        onToggle: (isOn: boolean) => {
          this.session.settings.autoHideBarsOnScroll = isOn;
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsSegmentBlock({
        title: '列表密度与字号',
        desc: '调整条目卡片内边距、行距与全局正文缩放比例',
        labels: ['紧凑', '标准', '舒适大字'],
        selectedIdx: this.densityIndex(),
        onSelect: (idx: number) => {
          const modes: string[] = ['compact', 'standard', 'comfortable'];
          this.session.settings.densityMode = modes[idx] ?? 'standard';
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsToggleBlock({
        title: '章节格子动效与触感反馈',
        desc: '点亮或长按追番章节格子时启用弹性缩放与轻触感微振反馈',
        isOn: this.session.settings.enableGridHaptic,
        onToggle: (isOn: boolean) => {
          this.session.settings.enableGridHaptic = isOn;
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsSegmentBlock({
        title: '半模态面板默认展开高度',
        desc: '控制条目详情、日志/帖子阅读器及设置弹窗的初始高度档位',
        labels: ['大屏展开', '适中高度'],
        selectedIdx: this.session.settings.defaultSheetDetent === 'medium' ? 1 : 0,
        onSelect: (idx: number) => {
          this.session.settings.defaultSheetDetent = idx === 1 ? 'medium' : 'large';
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsToggleBlock({
        title: '减弱动态效果',
        desc: '开启后关闭一镜到底卡片展开与弹簧过渡动画，提升低端设备流畅度与无障碍体验',
        isOn: this.session.settings.reduceMotion,
        onToggle: (isOn: boolean) => {
          this.session.settings.reduceMotion = isOn;
          this.session.saveSettings();
        }
      })
    }
    .width('100%')
  }

  @Builder
  private buildLanguageSheetBody() {
    Column({ space: 20 }) {
      SettingsSegmentBlock({
        title: '条目标题显示语言',
        desc: '控制发现榜、每日放送、进度格子与条目详情优先显示中文译名或日文原名',
        labels: ['优先中文', '优先原名', '双语显示'],
        selectedIdx: this.languageIndex(),
        onSelect: (idx: number) => {
          const langs: string[] = ['cn', 'original', 'bilingual'];
          this.session.settings.titleLanguage = langs[idx] ?? 'cn';
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsSegmentBlock({
        title: '长文阅读字号',
        desc: '独立调节日志与帖子正文及回复的文字大小，不影响全局列表密度',
        labels: ['小', '标准', '较大', '大'],
        selectedIdx: this.readerFontIndex(),
        onSelect: (idx: number) => {
          const scales: number[] = [0.9, 1.0, 1.12, 1.25];
          this.session.settings.readerFontScale = scales[idx] ?? 1.0;
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsSegmentBlock({
        title: '时间显示格式',
        desc: '统一控制吐槽、日志、帖子、超展开与时间胶囊的时间展示方式',
        labels: ['相对时间', '绝对时间'],
        selectedIdx: this.session.settings.timeDisplayMode === 'absolute' ? 1 : 0,
        onSelect: (idx: number) => {
          this.session.settings.timeDisplayMode = idx === 1 ? 'absolute' : 'relative';
          this.session.saveSettings();
        }
      })
    }
    .width('100%')
  }

  @Builder
  private buildFilterSheetBody() {
    Column({ space: 20 }) {
      SettingsToggleBlock({
        title: '过滤 NSFW / 敏感条目',
        desc: '在排行榜、放送表与搜索结果中自动隐藏标记为敏感的条目',
        isOn: this.session.settings.filterNsfw,
        onToggle: (isOn: boolean) => {
          this.session.settings.filterNsfw = isOn;
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      Column({ space: 10 }) {
        Column({ space: 3 }) {
          Text('超展开关键词屏蔽列表')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text('包含屏蔽词的超展开讨论帖将自动隐藏，不出现在列表流中')
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(18)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        TextInput({ placeholder: '输入要屏蔽的关键词…', text: this.blockWordDraft })
          .width('100%')
          .height(42)
          .fontSize(14)
          .fontColor($r('app.color.text_primary'))
          .placeholderColor($r('app.color.text_tertiary'))
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .onChange((val: string) => {
            this.blockWordDraft = val;
          })

        Button('添加到屏蔽列表', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
          .width('100%')
          .height(40)
          .fontSize(14)
          .enabled(this.blockWordDraft.trim().length > 0)
          .onClick(() => {
            this.handleAddBlockWord();
          })

        if (this.session.settings.rakuenBlockedKeywords.length > 0) {
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.session.settings.rakuenBlockedKeywords, (kw: string) => {
              Button(`${kw} ×`, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                .height(30)
                .fontSize(12)
                .margin({ right: 8, bottom: 8 })
                .onClick(() => {
                  this.handleRemoveBlockWord(kw);
                })
            }, (kw: string) => `blk_${kw}`)
          }
          .width('100%')
          .margin({ top: 4 })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
  }

  @Builder
  private buildDiscoverSheetBody() {
    Column({ space: 20 }) {
      SettingsToggleBlock({
        title: '发现页显示基本功能导航',
        desc: '在每日放送下方展示排行榜、新番、目录、年鉴、标签、日志、小组等快捷入口',
        isOn: this.session.settings.showBasicFunctionNav,
        onToggle: (isOn: boolean) => {
          this.session.settings.showBasicFunctionNav = isOn;
          this.session.saveSettings();
        }
      })

      SettingsSegmentBlock({
        title: '基本功能导航每行列数',
        desc: '选择发现页快捷入口网格在单行展示 4 个或 5 个图标',
        labels: ['4 列', '5 列'],
        selectedIdx: this.session.settings.discoverBasicNavColumns === 4 ? 0 : 1,
        onSelect: (idx: number) => {
          this.session.settings.discoverBasicNavColumns = idx === 0 ? 4 : 5;
          this.session.saveSettings();
        }
      })

      // Intuitive Basic Function Nav Grid Editor (二.3.B)
      Column({ space: 10 }) {
        Column({ space: 3 }) {
          Row() {
            Text(`基本功能导航网格 (${this.activeBasicNavEntries().length}/${BASIC_NAV_CATALOG.length})`)
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
            Blank()
            Text('恢复默认')
              .fontSize(12)
              .fontColor(this.session.accentStrongColor())
              .padding({ left: 8, right: 4, top: 2, bottom: 2 })
              .onClick(() => {
                this.session.settings.resetBasicNav();
                this.selectedBasicNavKey = '';
                this.session.saveSettings();
                this.showToast('已恢复默认导航网格');
              })
          }
          .width('100%')
          Text('点击图标选中后使用左移/右移调整顺序；点击右上角 × 移除（至少保留 1 项）')
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(18)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Grid() {
          ForEach(this.activeBasicNavEntries(), (entry: BasicNavEntry) => {
            GridItem() {
              Stack({ alignContent: Alignment.TopEnd }) {
                Column({ space: 4 }) {
                  Stack({ alignContent: Alignment.Center }) {
                    SymbolGlyph(entry.icon)
                      .fontSize(18)
                      .fontColor([this.session.accentStrongColor()])
                  }
                  .width(34)
                  .height(34)
                  .borderRadius(10)
                  .backgroundColor(this.session.accentSoftColor())

                  Text(entry.label)
                    .fontSize(11)
                    .fontWeight(this.selectedBasicNavKey === entry.key ? FontWeight.Bold : FontWeight.Medium)
                    .fontColor($r('app.color.text_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .width('100%')
                .height(74)
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)
                .backgroundColor(this.selectedBasicNavKey === entry.key
                  ? this.session.accentSoftColor()
                  : $r('app.color.bg_surface_muted'))
                .borderRadius(DesignTokens.RADIUS_SM)
                .border({
                  width: this.selectedBasicNavKey === entry.key ? 1.4 : 0,
                  color: this.session.accentColor()
                })
                .onClick(() => {
                  this.selectedBasicNavKey = this.selectedBasicNavKey === entry.key ? '' : entry.key;
                })

                if (this.activeBasicNavEntries().length > 1) {
                  Stack({ alignContent: Alignment.Center }) {
                    SymbolGlyph($r('sys.symbol.xmark'))
                      .fontSize(9)
                      .fontWeight(FontWeight.Bold)
                      .fontColor([Color.White])
                  }
                  .width(18)
                  .height(18)
                  .borderRadius(9)
                  .backgroundColor('#C0000000')
                  .margin({ top: 3, right: 3 })
                  .onClick(() => {
                    const removed: boolean = this.session.settings.removeBasicNav(entry.key);
                    if (removed) {
                      if (this.selectedBasicNavKey === entry.key) {
                        this.selectedBasicNavKey = '';
                      }
                      this.session.saveSettings();
                    }
                  })
                }
              }
              .width('100%')
              .height(74)
            }
          }, (entry: BasicNavEntry) => `enbnav_${entry.key}`)
        }
        .columnsTemplate(this.session.settings.discoverBasicNavColumns === 4 ? '1fr 1fr 1fr 1fr' : '1fr 1fr 1fr 1fr 1fr')
        .columnsGap(8)
        .rowsGap(8)
        .width('100%')
        .height(this.basicNavPreviewHeight())

        if (this.selectedBasicNavIndex() >= 0) {
          Row({ space: 10 }) {
            Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
              Row({ space: 4 }) {
                SymbolGlyph($r('sys.symbol.arrow_left'))
                  .fontSize(13)
                  .fontColor([$r('app.color.text_primary')])
                Text('左移')
                  .fontSize(13)
                  .fontColor($r('app.color.text_primary'))
              }
            }
            .layoutWeight(1)
            .height(36)
            .enabled(this.selectedBasicNavIndex() > 0)
            .onClick(() => {
              this.session.settings.moveBasicNav(this.selectedBasicNavKey, -1);
              this.session.saveSettings();
            })

            Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
              Row({ space: 4 }) {
                Text('右移')
                  .fontSize(13)
                  .fontColor($r('app.color.text_primary'))
                SymbolGlyph($r('sys.symbol.arrow_right'))
                  .fontSize(13)
                  .fontColor([$r('app.color.text_primary')])
              }
            }
            .layoutWeight(1)
            .height(36)
            .enabled(this.selectedBasicNavIndex() < this.activeBasicNavEntries().length - 1)
            .onClick(() => {
              this.session.settings.moveBasicNav(this.selectedBasicNavKey, 1);
              this.session.saveSettings();
            })
          }
          .width('100%')
        }

        if (this.hiddenBasicNavEntries().length > 0) {
          Column({ space: 6 }) {
            Text('未添加的入口（点击添加）')
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))

            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.hiddenBasicNavEntries(), (entry: BasicNavEntry) => {
                Row({ space: 5 }) {
                  SymbolGlyph($r('sys.symbol.plus'))
                    .fontSize(12)
                    .fontColor([this.session.accentStrongColor()])
                  Text(entry.label)
                    .fontSize(12)
                    .fontColor($r('app.color.text_primary'))
                }
                .padding({ left: 10, right: 12, top: 6, bottom: 6 })
                .backgroundColor($r('app.color.bg_surface_muted'))
                .borderRadius(DesignTokens.RADIUS_PILL)
                .margin({ right: 8, bottom: 8 })
                .onClick(() => {
                  this.session.settings.addBasicNav(entry.key);
                  this.session.saveSettings();
                })
              }, (entry: BasicNavEntry) => `hdbnav_${entry.key}`)
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsSegmentBlock({
        title: '各频道近期注目卡片数量',
        desc: '自动档位按屏幕宽度显示（手机 6 张 / 折叠屏 10 张 / 大屏 15 张）',
        labels: ['自动', '6 张', '10 张', '15 张'],
        selectedIdx: this.featuredCountModeIndex(),
        onSelect: (idx: number) => {
          const modes: string[] = ['auto', '6', '10', '15'];
          this.session.settings.discoverFeaturedCountMode = modes[idx] ?? 'auto';
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      Column({ space: 10 }) {
        Column({ space: 3 }) {
          Text('频道显示与排序')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text('控制发现页「各频道近期注目」展示哪些频道及上下排列顺序')
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        ForEach(this.session.settings.discoverChannelOrder, (slug: string, idx: number) => {
          Row({ space: 8 }) {
            Text(ChannelMeta.slugToLabel(slug))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)

            Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
              SymbolGlyph($r('sys.symbol.chevron_up'))
                .fontSize(14)
                .fontColor([$r('app.color.text_secondary')])
            }
            .width(30)
            .height(30)
            .enabled(idx > 0)
            .onClick(() => {
              this.session.settings.moveChannelOrder(slug, -1);
              this.session.saveSettings();
            })

            Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
              SymbolGlyph($r('sys.symbol.chevron_down'))
                .fontSize(14)
                .fontColor([$r('app.color.text_secondary')])
            }
            .width(30)
            .height(30)
            .enabled(idx < this.session.settings.discoverChannelOrder.length - 1)
            .onClick(() => {
              this.session.settings.moveChannelOrder(slug, 1);
              this.session.saveSettings();
            })

            Toggle({ type: ToggleType.Switch, isOn: this.session.settings.isChannelEnabled(slug) })
              .selectedColor(this.session.accentColor())
              .onChange((isOn: boolean) => {
                this.session.settings.toggleChannelEnabled(slug, isOn);
                this.session.saveSettings();
              })
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 8, bottom: 8 })
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .alignItems(VerticalAlign.Center)
        }, (slug: string) => `dch_${slug}`)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      Column({ space: 14 }) {
        Column({ space: 3 }) {
          Text('频道页板块显示')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text('按需控制进入各频道聚合页后展示的功能模块')
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        SettingsToggleBlock({
          title: '注目榜',
          desc: '展示该频道近 30 日关注热度榜单',
          isOn: this.session.settings.showChannelRank,
          onToggle: (isOn: boolean) => {
            this.session.settings.showChannelRank = isOn;
            this.session.saveSettings();
          }
        })
        SettingsToggleBlock({
          title: '好友最近关注',
          desc: '通过网页 Cookie 同步好友关注动态',
          isOn: this.session.settings.showChannelFriends,
          onToggle: (isOn: boolean) => {
            this.session.settings.showChannelFriends = isOn;
            this.session.saveSettings();
          }
        })
        SettingsToggleBlock({
          title: '未绑定 Cookie 时展示全站兜底动态',
          desc: '开启后在未登录网页 Cookie 时显示同频道近期公开收藏作为参考',
          isOn: this.session.settings.channelFriendFallbackToPublic,
          onToggle: (isOn: boolean) => {
            this.session.settings.channelFriendFallbackToPublic = isOn;
            this.session.saveSettings();
          }
        })
        SettingsToggleBlock({
          title: '最新日志',
          desc: '展示该频道最新用户评论长文',
          isOn: this.session.settings.showChannelBlogs,
          onToggle: (isOn: boolean) => {
            this.session.settings.showChannelBlogs = isOn;
            this.session.saveSettings();
          }
        })
        SettingsToggleBlock({
          title: '最新帖子',
          desc: '展示该频道条目最新讨论帖',
          isOn: this.session.settings.showChannelTopics,
          onToggle: (isOn: boolean) => {
            this.session.settings.showChannelTopics = isOn;
            this.session.saveSettings();
          }
        })
        SettingsToggleBlock({
          title: '标签',
          desc: '展示热门标签并支持直达标签筛选',
          isOn: this.session.settings.showChannelTags,
          onToggle: (isOn: boolean) => {
            this.session.settings.showChannelTags = isOn;
            this.session.saveSettings();
          }
        })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsSegmentBlock({
        title: '排行榜默认分类',
        desc: '打开「排行榜」独立页时默认加载的作品类型',
        labels: ['动画', '书籍', '游戏', '音乐', '三次元'],
        selectedIdx: this.rankTypeIndex(),
        onSelect: (idx: number) => {
          const codes: number[] = [
            SubjectTypeCode.ANIME,
            SubjectTypeCode.BOOK,
            SubjectTypeCode.GAME,
            SubjectTypeCode.MUSIC,
            SubjectTypeCode.REAL
          ];
          this.session.settings.defaultRankSubjectType = codes[idx] ?? SubjectTypeCode.ANIME;
          this.session.saveSettings();
        }
      })
    }
    .width('100%')
  }

  @Builder
  private buildSubjectSheetBody() {
    Column({ space: 20 }) {
      SettingsSegmentBlock({
        title: '简介默认预览行数',
        desc: '折叠状态下条目简介区最多显示的行数',
        labels: ['3 行', '5 行', '8 行'],
        selectedIdx: this.summaryLinesIndex(),
        onSelect: (idx: number) => {
          const opts: number[] = [3, 5, 8];
          this.session.settings.subjectSummaryLines = opts[idx] ?? 5;
          this.session.saveSettings();
        }
      })

      SettingsSegmentBlock({
        title: '日志默认预览条数',
        desc: '条目详情页「日志」板块默认展示的影评数量',
        labels: ['2 条', '3 条', '5 条'],
        selectedIdx: this.blogPreviewIndex(),
        onSelect: (idx: number) => {
          const opts: number[] = [2, 3, 5];
          this.session.settings.subjectBlogPreviewCount = opts[idx] ?? 3;
          this.session.saveSettings();
        }
      })

      SettingsSegmentBlock({
        title: '帖子默认预览条数',
        desc: '条目详情页「帖子」板块默认展示的讨论数量',
        labels: ['2 条', '4 条', '6 条'],
        selectedIdx: this.topicPreviewIndex(),
        onSelect: (idx: number) => {
          const opts: number[] = [2, 4, 6];
          this.session.settings.subjectTopicPreviewCount = opts[idx] ?? 4;
          this.session.saveSettings();
        }
      })

      SettingsSegmentBlock({
        title: '吐槽默认预览条数',
        desc: '条目详情页「吐槽」板块默认展示的短评数量',
        labels: ['2 条', '4 条', '6 条'],
        selectedIdx: this.commentPreviewIndex(),
        onSelect: (idx: number) => {
          const opts: number[] = [2, 4, 6];
          this.session.settings.subjectCommentPreviewCount = opts[idx] ?? 4;
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsSegmentBlock({
        title: '点击日志 / 帖子打开方式',
        desc: '选择直接点击条目页内日志或帖子时的阅读容器（左滑仍展开列表面板）',
        labels: ['半模态面板', '独立页面'],
        selectedIdx: this.session.settings.subjectPostOpenMode === 'page' ? 1 : 0,
        onSelect: (idx: number) => {
          this.session.settings.subjectPostOpenMode = idx === 1 ? 'page' : 'sheet';
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsToggleBlock({
        title: '显示左滑详情提示浮层',
        desc: '在章节、简介、日志、帖子与吐槽右侧叠加渐隐模糊与左箭头引导（关闭后仍支持左滑）',
        isOn: this.session.settings.showSubjectSwipeHint,
        onToggle: (isOn: boolean) => {
          this.session.settings.showSubjectSwipeHint = isOn;
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      Column({ space: 10 }) {
        Column({ space: 3 }) {
          Row() {
            Text('板块显示与排序')
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
            Blank()
            Text('恢复默认')
              .fontSize(12)
              .fontColor(this.session.accentStrongColor())
              .padding({ left: 8, right: 4, top: 2, bottom: 2 })
              .onClick(() => {
                this.session.settings.resetSubjectSections();
                this.session.saveSettings();
                this.showToast('已恢复默认板块顺序');
              })
          }
          .width('100%')
          Text('控制条目详情页下半部各板块的显示开关与上下顺序')
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        ForEach(this.session.settings.subjectSectionOrder, (secKey: string, idx: number) => {
          Row({ space: 8 }) {
            Text(this.subjectSectionLabel(secKey))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)

            Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
              SymbolGlyph($r('sys.symbol.chevron_up'))
                .fontSize(14)
                .fontColor([$r('app.color.text_secondary')])
            }
            .width(30)
            .height(30)
            .enabled(idx > 0)
            .onClick(() => {
              this.session.settings.moveSubjectSection(secKey, -1);
              this.session.saveSettings();
            })

            Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
              SymbolGlyph($r('sys.symbol.chevron_down'))
                .fontSize(14)
                .fontColor([$r('app.color.text_secondary')])
            }
            .width(30)
            .height(30)
            .enabled(idx < this.session.settings.subjectSectionOrder.length - 1)
            .onClick(() => {
              this.session.settings.moveSubjectSection(secKey, 1);
              this.session.saveSettings();
            })

            Toggle({ type: ToggleType.Switch, isOn: this.session.settings.isSubjectSectionEnabled(secKey) })
              .selectedColor(this.session.accentColor())
              .onChange((isOn: boolean) => {
                this.session.settings.toggleSubjectSection(secKey, isOn);
                this.session.saveSettings();
              })
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 8, bottom: 8 })
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .alignItems(VerticalAlign.Center)
        }, (secKey: string) => `ssec_${secKey}`)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
  }

  @Builder
  private buildCapsuleSheetBody() {
    Column({ space: 12 }) {
      Column({ space: 3 }) {
        Text('时间胶囊默认动态类型')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Text(`下次冷启动进入「时间胶囊」页时默认展示的动态分类（当前已选：${this.capsuleTypeSummary()}）`)
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .lineHeight(18)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Row() {
        BgmNativeChipBar({
          labels: this.capsuleLabels,
          selectedIndex: this.capsuleTypeIndex(),
          inTitleBar: false,
          horizontalSpace: 0,
          verticalPadding: 6,
          onSelectIndex: (idx: number) => {
            if (idx >= 0 && idx < CAPSULE_CATEGORY_OPTIONS.length) {
              this.session.settings.defaultCapsuleType = CAPSULE_CATEGORY_OPTIONS[idx].key;
              this.session.saveSettings();
            }
          }
        })
      }
      .width('100%')

      Text('左右滑动可浏览全部 10 个分类；仅在冷启动初始化时间胶囊时生效，不会覆盖当前已切换的分类。')
        .fontSize(12)
        .fontColor($r('app.color.text_tertiary'))
        .lineHeight(18)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private buildProgressSheetBody() {
    Column({ space: 20 }) {
      SettingsSegmentBlock({
        title: '章节格子轻触动作',
        desc: '自定义单次轻触进度格子的行为（长按始终弹出完整五态与讨论面板）',
        labels: ['点亮看过', '操作面板', '仅预览'],
        selectedIdx: this.episodeTapIndex(),
        onSelect: (idx: number) => {
          const keys: string[] = ['toggle', 'sheet', 'preview'];
          this.session.settings.episodeTapAction = keys[idx] ?? 'toggle';
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsToggleBlock({
        title: '显示尚未放送的章节格子',
        desc: '关闭后在进度卡片中隐藏未到首播日期的灰色占位章节',
        isOn: this.session.settings.showUnairedEpisodes,
        onToggle: (isOn: boolean) => {
          this.session.settings.showUnairedEpisodes = isOn;
          this.session.saveSettings();
        }
      })
    }
    .width('100%')
  }

  @Builder
  private buildRakuenSheetBody() {
    Column({ space: 20 }) {
      SettingsSegmentBlock({
        title: '超展开默认讨论频道',
        desc: '打开「超展开」页时默认选中的社区频道',
        labels: ['全部', '小组', '条目', '章节', '人物'],
        selectedIdx: this.rakuenChannelIndex(),
        onSelect: (idx: number) => {
          const keys: string[] = ['all', 'group', 'subject', 'ep', 'mono'];
          this.session.settings.defaultRakuenFilter = keys[idx] ?? 'all';
          this.session.saveSettings();
        }
      })
    }
    .width('100%')
  }

  @Builder
  private buildStartupSheetBody() {
    Column({ space: 20 }) {
      SettingsToggleBlock({
        title: '记忆上次退出时的页签',
        desc: '开启后冷启动自动回到上次离开时所在的一级栏目，覆盖下方固定默认页签',
        isOn: this.session.settings.rememberLastTab,
        onToggle: (isOn: boolean) => {
          this.session.settings.rememberLastTab = isOn;
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsSegmentBlock({
        title: '启动默认进入页签',
        desc: '选择下次冷启动应用时默认打开的一级栏目',
        labels: ['发现', '胶囊', '进度', '超展开', '时光机'],
        selectedIdx: this.session.settings.defaultTabIndex,
        onSelect: (idx: number) => {
          this.session.settings.defaultTabIndex = idx;
          this.session.saveSettings();
        }
      })
    }
    .width('100%')
  }

  @Builder
  private buildNetworkSheetBody() {
    Column({ space: 20 }) {
      SettingsToggleBlock({
        title: '自定义 HTTP 代理',
        desc: '开启后应用的接口请求与封面加载将经由下方指定的代理服务器转发',
        isOn: this.session.settings.proxyEnabled,
        onToggle: (isOn: boolean) => {
          this.session.settings.proxyEnabled = isOn;
          this.session.saveSettings();
        }
      })

      if (this.session.settings.proxyEnabled) {
        Column({ space: 10 }) {
          Text('代理服务器地址与端口')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))

          Row({ space: 10 }) {
            TextInput({ placeholder: ApiConstants.DEFAULT_PROXY_HOST, text: this.proxyHostDraft })
              .layoutWeight(2)
              .height(42)
              .fontSize(14)
              .fontColor($r('app.color.text_primary'))
              .placeholderColor($r('app.color.text_tertiary'))
              .backgroundColor($r('app.color.bg_surface_muted'))
              .borderRadius(DesignTokens.RADIUS_SM)
              .onChange((val: string) => {
                this.proxyHostDraft = val;
              })

            TextInput({ placeholder: `${ApiConstants.DEFAULT_PROXY_PORT}`, text: this.proxyPortDraft })
              .layoutWeight(1)
              .height(42)
              .fontSize(14)
              .type(InputType.Number)
              .fontColor($r('app.color.text_primary'))
              .placeholderColor($r('app.color.text_tertiary'))
              .backgroundColor($r('app.color.bg_surface_muted'))
              .borderRadius(DesignTokens.RADIUS_SM)
              .onChange((val: string) => {
                this.proxyPortDraft = val;
              })
          }
          .width('100%')

          Button('保存代理设置', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
            .width('100%')
            .height(40)
            .fontSize(14)
            .onClick(() => {
              this.handleSaveProxy();
            })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsSegmentBlock({
        title: 'Bangumi 数据源域名',
        desc: '用于超展开、时间胶囊、章节讨论解析及网页来源访问',
        labels: ['bgm.tv', 'bangumi.tv', 'chii.in'],
        selectedIdx: this.domainIndex(),
        onSelect: (idx: number) => {
          const domains: string[] = ['bgm.tv', 'bangumi.tv', 'chii.in'];
          this.session.settings.siteDomain = domains[idx] ?? 'bgm.tv';
          this.session.saveSettings();
          this.showToast(`已切换数据源域名为 ${this.session.settings.siteDomain}`);
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsSegmentBlock({
        title: '连接超时时间',
        desc: '控制建立网络连接的最长等待时间（弱网或代理不稳定时可调大）',
        labels: ['10 秒', '15 秒', '30 秒'],
        selectedIdx: this.connectTimeoutIndex(),
        onSelect: (idx: number) => {
          const opts: number[] = [10, 15, 30];
          this.session.settings.connectTimeoutSec = opts[idx] ?? 15;
          this.session.saveSettings();
        }
      })

      SettingsSegmentBlock({
        title: '读取超时时间',
        desc: '控制等待接口响应与页面正文下载的最长时间',
        labels: ['15 秒', '20 秒', '40 秒'],
        selectedIdx: this.readTimeoutIndex(),
        onSelect: (idx: number) => {
          const opts: number[] = [15, 20, 40];
          this.session.settings.readTimeoutSec = opts[idx] ?? 20;
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      // Network diagnostics (Label row -> Button row -> Result rows)
      Column({ space: 10 }) {
        Column({ space: 3 }) {
          Text('网络连通性诊断')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text('实时测试 Bangumi Open API 与所选主站域名的连通状态和响应延迟')
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(18)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Button(this.isDiagnosing ? '正在检测连通性…' : '立即检测连通性', {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.NORMAL
        })
          .width('100%')
          .height(40)
          .fontSize(14)
          .enabled(!this.isDiagnosing)
          .onClick(() => {
            this.handleRunDiagnostics();
          })

        if (this.apiPingText.length > 0 || this.webPingText.length > 0) {
          Column({ space: 8 }) {
            Row({ space: 8 }) {
              Column()
                .width(8)
                .height(8)
                .borderRadius(4)
                .backgroundColor(this.apiPingOk ? '#2EB872' : '#E5484D')
              Text('Bangumi Open API')
                .fontSize(13)
                .fontColor($r('app.color.text_secondary'))
              Blank()
              Text(this.apiPingText)
                .fontSize(12)
                .fontColor(this.apiPingOk ? '#2EB872' : '#E5484D')
            }
            .width('100%')
            .padding(12)
            .backgroundColor($r('app.color.bg_surface_muted'))
            .borderRadius(DesignTokens.RADIUS_SM)

            Row({ space: 8 }) {
              Column()
                .width(8)
                .height(8)
                .borderRadius(4)
                .backgroundColor(this.webPingOk ? '#2EB872' : '#E5484D')
              Text(`Bangumi 主站 (${this.session.settings.siteDomain})`)
                .fontSize(13)
                .fontColor($r('app.color.text_secondary'))
              Blank()
              Text(this.webPingText)
                .fontSize(12)
                .fontColor(this.webPingOk ? '#2EB872' : '#E5484D')
            }
            .width('100%')
            .padding(12)
            .backgroundColor($r('app.color.bg_surface_muted'))
            .borderRadius(DesignTokens.RADIUS_SM)
          }
          .width('100%')
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
  }

  @Builder
  private buildMediaCacheSheetBody() {
    Column({ space: 20 }) {
      SettingsSegmentBlock({
        title: '封面与头像清晰度策略',
        desc: '控制条目海报与角色头像在移动网络或 Wi-Fi 下的默认清晰度',
        labels: ['Wi-Fi 高清', '始终高清', '省流中图'],
        selectedIdx: this.imageQualityIndex(),
        onSelect: (idx: number) => {
          const keys: string[] = ['auto', 'high', 'medium'];
          this.session.settings.imageQuality = keys[idx] ?? 'auto';
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsToggleBlock({
        title: '仅 Wi-Fi 后台静默刷新',
        desc: '开启后在移动网络下命中本地缓存时跳过后台静默拉取，节省流量',
        isOn: this.session.settings.wifiOnlySilentRefresh,
        onToggle: (isOn: boolean) => {
          this.session.settings.wifiOnlySilentRefresh = isOn;
          this.session.saveSettings();
        }
      })

      SettingsSegmentBlock({
        title: '缓存新鲜度策略',
        desc: '在此时间窗口内命中缓存的板块不重复发起后台刷新（手动下拉仍会强制更新）',
        labels: ['每次刷新', '15 分钟', '1 小时', '6 小时'],
        selectedIdx: this.cacheFreshIndex(),
        onSelect: (idx: number) => {
          const opts: number[] = [0, 15, 60, 360];
          this.session.settings.cacheFreshMinutes = opts[idx] ?? 0;
          this.session.saveSettings();
        }
      })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      // Granular Cache Management (4b)
      Column({ space: 12 }) {
        Text('分项缓存与本地痕迹清理')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))

        Column({ space: 8 }) {
          Column({ space: 3 }) {
            Text(`代理图片内存：${this.cachedImageCount} 张 (${this.formatStorageSize(this.cachedImageKb)})`)
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
            Text(`代理图片磁盘：${this.cachedImageDiskCount} 份 (${this.formatStorageSize(this.cachedImageDiskKb)})`)
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
            Text(`原图缓存：${this.cachedOrigImageCount} 份 (${this.formatStorageSize(this.cachedOrigImageKb)})`)
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
          }
          .alignItems(HorizontalAlign.Start)
          Button('清理图片缓存', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .width('100%')
            .height(38)
            .fontSize(13)
            .onClick(() => {
              this.session.clearImageCacheAsync().then(() => {
                this.refreshCacheStats();
                this.showToast('已清理图片缓存');
              });
            })
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface_muted'))
        .borderRadius(DesignTokens.RADIUS_SM)
        .alignItems(HorizontalAlign.Start)

        Column({ space: 8 }) {
          Column({ space: 3 }) {
            Text(`接口 JSON 缓存：${this.cachedApiFileCount} 份 (${this.formatStorageSize(this.cachedApiKb)})`)
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
            Text(`本次会话成功请求：${this.cachedApiCount} 次`)
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
          }
          .alignItems(HorizontalAlign.Start)
          Button('清理接口缓存', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .width('100%')
            .height(38)
            .fontSize(13)
            .onClick(() => {
              this.session.clearApiJsonCacheAsync().then(() => {
                this.refreshCacheStats();
                this.showToast('已清理接口 JSON 缓存');
              });
            })
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface_muted'))
        .borderRadius(DesignTokens.RADIUS_SM)
        .alignItems(HorizontalAlign.Start)

        Column({ space: 8 }) {
          Text(`网页登录 Cookie：${this.session.hasWebCookie ? '已保存（仅向 Bangumi 官方域名携带）' : '未保存'}`)
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
          Button('清除网页 Cookie', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .width('100%')
            .height(38)
            .fontSize(13)
            .enabled(this.session.hasWebCookie)
            .onClick(() => {
              this.session.clearWebCookie().then(() => {
                this.showToast('已清除网页登录 Cookie');
              });
            })
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface_muted'))
        .borderRadius(DesignTokens.RADIUS_SM)
        .alignItems(HorizontalAlign.Start)

        Button('一键清理图片与接口缓存', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
          .width('100%')
          .height(40)
          .fontSize(14)
          .onClick(() => {
            this.session.clearAllCachesAsync().then(() => {
              this.refreshCacheStats();
              this.showToast('已清理图片与接口缓存');
            });
          })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsToggleBlock({
        title: '记录本地搜索历史',
        desc: `关闭后搜索关键词将不再保存到本机（当前共 ${this.cachedSearchCount} 条）`,
        isOn: this.session.settings.saveSearchHistory,
        onToggle: (isOn: boolean) => {
          this.session.settings.saveSearchHistory = isOn;
          this.session.saveSettings();
        }
      })

      Button('清空已有搜索历史', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
        .width('100%')
        .height(40)
        .fontSize(14)
        .onClick(() => {
          this.session.clearSearchHistory().then(() => {
            this.refreshCacheStats();
            this.showToast('搜索历史已清空');
          });
        })
    }
    .width('100%')
  }

  @Builder
  private buildTokenSheetBody() {
    Column({ space: 16 }) {
      Column({ space: 4 }) {
        Text(this.session.isLoggedIn ? '已绑定 Bangumi 账号' : '未绑定 Personal Access Token')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text('绑定后可同步云端在看进度、个人收藏列表与评分评价，Token 仅加密保存在本机沙箱。')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .lineHeight(18)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      if (this.session.isLoggedIn) {
        Row({ space: 12 }) {
          if (this.session.currentUser.avatarUrl.length > 0) {
            Image(this.session.currentUser.avatarUrl)
              .width(48)
              .height(48)
              .borderRadius(24)
              .objectFit(ImageFit.Cover)
          } else {
            BgmAppIcon({ iconSize: 48, iconRadius: 14 })
          }
          Column({ space: 3 }) {
            Text(this.session.currentUser.displayName())
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Text(`@${this.session.currentUser.username} · UID ${this.session.currentUser.id}`)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding(14)
        .backgroundColor($r('app.color.bg_surface_muted'))
        .borderRadius(DesignTokens.RADIUS_SM)

        Button('解绑并退出当前账号', {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.NORMAL,
          role: ButtonRole.ERROR
        })
          .width('100%')
          .height(42)
          .fontSize(14)
          .onClick(() => {
            this.handleLogout();
          })
      } else {
        Text(`获取步骤：在浏览器登录 Bangumi 后访问 ${ApiConstants.TOKEN_PORTAL_URL} 创建 Personal Access Token 并粘贴至下方。`)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .lineHeight(18)
          .width('100%')
          .padding(12)
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)

        TextInput({ placeholder: '粘贴 Personal Access Token', text: this.tokenDraft })
          .width('100%')
          .height(44)
          .fontSize(14)
          .fontColor($r('app.color.text_primary'))
          .placeholderColor($r('app.color.text_tertiary'))
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .type(InputType.Password)
          .onChange((val: string) => {
            this.tokenDraft = val;
            this.tokenError = '';
          })

        if (this.tokenError.length > 0) {
          Text(this.tokenError)
            .fontSize(12)
            .fontColor('#E5484D')
            .width('100%')
        }

        Button(this.isBindingToken ? '正在验证 Token…' : '验证并绑定账号', {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.EMPHASIZED
        })
          .width('100%')
          .height(42)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .backgroundColor(this.session.accentColor())
          .enabled(!this.isBindingToken && this.tokenDraft.trim().length > 0)
          .onClick(() => {
            this.handleBindToken();
          })
      }

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      Column({ space: 10 }) {
        Column({ space: 3 }) {
          Text('网页登录同步 Cookie（好友关注专用）')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text(this.session.hasWebCookie
            ? '当前已同步 bgm.tv 网页 Cookie，频道页将拉取真实「好友最近关注」'
            : 'Bangumi Open API Token 无法直接读取频道页好友动态，通过内置网页登录同步 Cookie 即可启用')
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(18)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Button(this.session.hasWebCookie ? '管理 / 重新同步网页 Cookie' : '前往内置网页登录同步 Cookie', {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.NORMAL
        })
          .width('100%')
          .height(40)
          .fontSize(14)
          .onClick(() => {
            this.showCategorySheet = false;
            this.navPathStack.pushPathByName(RouteNames.WEB_LOGIN, null);
          })

        if (this.session.hasWebCookie) {
          Button('清除已同步的网页 Cookie', {
            type: ButtonType.Capsule,
            buttonStyle: ButtonStyleMode.NORMAL,
            role: ButtonRole.ERROR
          })
            .width('100%')
            .height(38)
            .fontSize(13)
            .onClick(() => {
              this.session.clearWebCookie();
              this.showToast('已清除网页 Cookie');
            })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
  }

  @Builder
  private buildSyncSheetBody() {
    Column({ space: 20 }) {
      // JSON Export / Import (strictly stacked buttons)
      Column({ space: 10 }) {
        Column({ space: 3 }) {
          Text('JSON 备份与恢复')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text('导出或恢复完整应用设置、主题色、本地追番进度与搜索历史')
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(18)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Button('导出完整 JSON 备份（复制并保存沙箱）', {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.EMPHASIZED
        })
          .width('100%')
          .height(40)
          .fontSize(14)
          .onClick(() => {
            this.handleExportBackup();
          })

        Button('仅导出应用设置 JSON（不含进度/凭证）', {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.NORMAL
        })
          .width('100%')
          .height(40)
          .fontSize(14)
          .onClick(() => {
            this.handleExportSettingsOnly();
          })

        Button('从 JSON 导入恢复（自动识别格式）', {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.NORMAL
        })
          .width('100%')
          .height(40)
          .fontSize(14)
          .onClick(() => {
            this.handleImportBackup();
          })

        TextArea({ placeholder: '粘贴导出的 JSON 备份内容，或留空以自动读取本机沙箱备份文件', text: this.backupJsonText })
          .width('100%')
          .height(96)
          .fontSize(12)
          .fontColor($r('app.color.text_primary'))
          .placeholderColor($r('app.color.text_tertiary'))
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .onChange((val: string) => {
            this.backupJsonText = val;
          })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      // WebDAV Cloud Sync
      Column({ space: 10 }) {
        Column({ space: 3 }) {
          Text('WebDAV 云同步')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text('将全部应用设置与本地追番进度同步至个人 WebDAV 网盘（支持坚果云、Alist、Nextcloud 等）')
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(18)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        TextInput({ placeholder: 'WebDAV 目录地址，如 https://dav.example.com/bangumi/', text: this.webDavUrlDraft })
          .width('100%')
          .height(42)
          .fontSize(13)
          .fontColor($r('app.color.text_primary'))
          .placeholderColor($r('app.color.text_tertiary'))
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .onChange((val: string) => {
            this.webDavUrlDraft = val;
          })

        TextInput({ placeholder: 'WebDAV 用户名', text: this.webDavUserDraft })
          .width('100%')
          .height(42)
          .fontSize(13)
          .fontColor($r('app.color.text_primary'))
          .placeholderColor($r('app.color.text_tertiary'))
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .onChange((val: string) => {
            this.webDavUserDraft = val;
          })

        TextInput({ placeholder: '应用密码 / Token', text: this.webDavPassDraft })
          .width('100%')
          .height(42)
          .fontSize(13)
          .type(InputType.Password)
          .fontColor($r('app.color.text_primary'))
          .placeholderColor($r('app.color.text_tertiary'))
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .onChange((val: string) => {
            this.webDavPassDraft = val;
          })

        TextInput({ placeholder: '备份文件名（默认 bangumi_hmos_backup.json）', text: this.webDavFileDraft })
          .width('100%')
          .height(42)
          .fontSize(13)
          .fontColor($r('app.color.text_primary'))
          .placeholderColor($r('app.color.text_tertiary'))
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .onChange((val: string) => {
            this.webDavFileDraft = val;
          })

        Row({ space: 10 }) {
          Button('保存配置', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .layoutWeight(1)
            .height(38)
            .fontSize(13)
            .enabled(!this.webDavBusy)
            .onClick(() => {
              this.handleSaveWebDavConfig();
            })

          Button('测试连接', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .layoutWeight(1)
            .height(38)
            .fontSize(13)
            .enabled(!this.webDavBusy)
            .onClick(() => {
              this.handleTestWebDav();
            })
        }
        .width('100%')

        Row({ space: 10 }) {
          Button('上传至云端', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
            .layoutWeight(1)
            .height(40)
            .fontSize(13)
            .enabled(!this.webDavBusy)
            .onClick(() => {
              this.handleUploadWebDav();
            })

          Button('从云端恢复', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .layoutWeight(1)
            .height(40)
            .fontSize(13)
            .enabled(!this.webDavBusy)
            .onClick(() => {
              this.handleDownloadWebDav();
            })
        }
        .width('100%')

        if (this.webDavStatusMsg.length > 0) {
          Text(this.webDavStatusMsg)
            .fontSize(12)
            .fontColor($r('app.color.bgm_blue'))
            .width('100%')
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
  }

  @Builder
  private buildDangerSheetBody() {
    Column({ space: 16 }) {
      Column({ space: 4 }) {
        Text('清除所有本地个人数据')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor('#E5484D')
        Text('此操作将解除当前 Bangumi Token 绑定，并清空本地追番进度、搜索历史与全部缓存。此操作无法撤销，建议先执行 JSON 备份或 WebDAV 上传。')
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .lineHeight(20)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Button('确认清除本地个人数据', {
        type: ButtonType.Capsule,
        buttonStyle: ButtonStyleMode.EMPHASIZED,
        role: ButtonRole.ERROR
      })
        .width('100%')
        .height(44)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .onClick(() => {
          this.session.clearAllPersonalData().then(() => {
            this.refreshCacheStats();
            this.showCategorySheet = false;
            this.showToast('已清除本地个人数据并退出登录');
          });
        })
    }
    .width('100%')
  }

  @Builder
  private buildCategorySheetContainer() {
    WithTheme({ theme: this.session.activeCustomTheme }) {
      Column() {
      Row() {
        Text(this.sheetTitle())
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
          this.showCategorySheet = false;
        })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 18, bottom: 12 })

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      Scroll() {
        Column() {
          if (this.activeSheetKey === 'theme') {
            this.buildThemeSheetBody()
          } else if (this.activeSheetKey === 'ui') {
            this.buildUiSheetBody()
          } else if (this.activeSheetKey === 'language') {
            this.buildLanguageSheetBody()
          } else if (this.activeSheetKey === 'filter') {
            this.buildFilterSheetBody()
          } else if (this.activeSheetKey === 'discover') {
            this.buildDiscoverSheetBody()
          } else if (this.activeSheetKey === 'subject') {
            this.buildSubjectSheetBody()
          } else if (this.activeSheetKey === 'capsule') {
            this.buildCapsuleSheetBody()
          } else if (this.activeSheetKey === 'progress') {
            this.buildProgressSheetBody()
          } else if (this.activeSheetKey === 'rakuen') {
            this.buildRakuenSheetBody()
          } else if (this.activeSheetKey === 'startup') {
            this.buildStartupSheetBody()
          } else if (this.activeSheetKey === 'network') {
            this.buildNetworkSheetBody()
          } else if (this.activeSheetKey === 'media_cache') {
            this.buildMediaCacheSheetBody()
          } else if (this.activeSheetKey === 'token') {
            this.buildTokenSheetBody()
          } else if (this.activeSheetKey === 'sync') {
            this.buildSyncSheetBody()
          } else if (this.activeSheetKey === 'danger') {
            this.buildDangerSheetBody()
          } else if (this.activeSheetKey === 'about') {
            this.buildAboutSheetBody()
          }
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 16, bottom: 32 })
      }
      .width('100%')
      .layoutWeight(1)
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    }
  }

  @Builder
  private buildGroupHeader(title: string) {
    SubHeaderV2({
      title: new SubHeaderV2Title({
        secondaryTitle: title
      })
    })
  }

  private buildDiagnosticText(): string {
    const mode: string = this.session.settings.colorMode;
    const proxyState: string = this.session.settings.proxyEnabled ? '已开启' : '未开启';
    const tokenState: string = this.session.isLoggedIn ? '已绑定' : '未绑定';
    const cookieState: string = this.session.hasWebCookie ? '已同步' : '未同步';
    return [
      `应用：BangumiArk v${HttpClient.getAppVersion()}`,
      `包名：${ApiConstants.BUNDLE_NAME}`,
      '系统基线：HarmonyOS API 26 (ArkUI V2 / UIDesignKit)',
      `站点域名：${this.session.settings.siteDomain}`,
      `外观模式：${mode} · 材质：${this.session.settings.materialStyle}`,
      `自定义代理：${proxyState}`,
      `Token 状态：${tokenState} · 网页 Cookie：${cookieState}`,
      `轻启应用 ID：${ApiConstants.QUIETSTART_APP_ID} (${ApiConstants.QUIETSTART_CHANNEL})`,
      `User-Agent：${HttpClient.getUserAgent()}`
    ].join('\n');
  }

  private async runManualUpdateCheck(): Promise<void> {
    if (this.isCheckingUpdate) {
      return;
    }
    this.isCheckingUpdate = true;
    this.updateCheckStatusText = '正在联系轻启商店检查新版本…';
    this.updateCheckIsAccent = false;
    const outcome: QuietStartCheckOutcome = await QuietStartUpdateService.checkManually(
      this.getUIContext(),
      this.session.accentStrongColor()
    );
    this.isCheckingUpdate = false;
    if (outcome.status !== 'cancelled') {
      this.updateCheckStatusText = outcome.message;
      this.updateCheckIsAccent = outcome.status === 'update';
    }
  }

  private async copyDiagnosticInfo(): Promise<void> {
    const ok: boolean = await WebDavSyncService.copyTextToClipboard(this.buildDiagnosticText());
    this.showToast(ok ? '已复制脱敏环境信息（不含凭据）' : '复制失败，请稍后重试');
  }

  @Builder
  private buildAboutInfoRow(label: string, value: string) {
    Column({ space: 2 }) {
      Text(label)
        .fontSize(11)
        .fontColor($r('app.color.text_tertiary'))
      Text(value)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .copyOption(CopyOptions.InApp)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private buildAboutLinkBlock(title: string, desc: string, buttonLabel: string, targetUrl: string) {
    Column({ space: 8 }) {
      Column({ space: 2 }) {
        Text(title)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Text(desc)
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .lineHeight(17)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Button(buttonLabel, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
        .width('100%')
        .height(38)
        .fontSize(13)
        .fontColor(this.session.accentStrongColor())
        .onClick(() => {
          this.session.openExternalUrl(targetUrl);
        })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private buildAboutBullet(text: string) {
    Row({ space: 8 }) {
      Text('•')
        .fontSize(13)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.session.accentStrongColor())
      Text(text)
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
        .lineHeight(19)
        .layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  private buildAboutSheetBody() {
    Column({ space: 14 }) {
      // Brand header
      Column({ space: 8 }) {
        BgmAppIcon({ iconSize: 68, iconRadius: 18 })
        Text('BangumiArk')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text(`v${HttpClient.getAppVersion()}`)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.session.accentStrongColor())
          .backgroundColor(this.session.accentSoftColor())
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .borderRadius(DesignTokens.RADIUS_PILL)
        Text('基于 HarmonyOS API 26 原生构建的 Bangumi 番组计划客户端，采用 ArkUI V2 与 UIDesignKit 沉浸光感设计。')
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .lineHeight(19)
          .textAlign(TextAlign.Center)
      }
      .width('100%')
      .padding({ top: 6, bottom: 6 })
      .alignItems(HorizontalAlign.Center)

      // Version update via QuietStart
      Column({ space: 10 }) {
        Column({ space: 3 }) {
          Text(`版本更新（轻启应用 ID：${ApiConstants.QUIETSTART_APP_ID}）`)
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          if (this.updateCheckStatusText.length > 0) {
            Text(this.updateCheckStatusText)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.updateCheckIsAccent ? this.session.accentStrongColor() : $r('app.color.text_secondary'))
              .padding({ top: 2 })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Button(this.isCheckingUpdate ? '正在检查更新…' : '立即检查更新', {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.EMPHASIZED
        })
          .width('100%')
          .height(42)
          .fontSize(14)
          .enabled(!this.isCheckingUpdate)
          .onClick(() => {
            this.runManualUpdateCheck();
          })

        Button('打开轻启商店应用页', {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.NORMAL
        })
          .width('100%')
          .height(38)
          .fontSize(13)
          .fontColor(this.session.accentStrongColor())
          .onClick(() => {
            this.session.openExternalUrl(ApiConstants.QUIETSTART_STORE_URL);
          })
      }
      .width('100%')
      .padding(14)
      .backgroundColor($r('app.color.bg_surface_muted'))
      .borderRadius(DesignTokens.RADIUS_MD)
      .alignItems(HorizontalAlign.Start)

      // App & runtime info
      Column({ space: 10 }) {
        Text('应用与运行信息')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        this.buildAboutInfoRow('版本号 / Build', `v${HttpClient.getAppVersion()}`)
        Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))
        this.buildAboutInfoRow('运行基线', 'HarmonyOS API 26 · ArkUI V2 · UIDesignKit')
        Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))
        this.buildAboutInfoRow('开发者', 'EnkanSakura')
        Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))
        this.buildAboutInfoRow('User-Agent', HttpClient.getUserAgent())
      }
      .width('100%')
      .padding(14)
      .backgroundColor($r('app.color.bg_surface_muted'))
      .borderRadius(DesignTokens.RADIUS_MD)
      .alignItems(HorizontalAlign.Start)

      // Project links
      Column({ space: 12 }) {
        Text('项目链接与反馈')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        this.buildAboutLinkBlock(
          'GitHub 仓库',
          ApiConstants.USER_AGENT_HOMEPAGE,
          '打开 GitHub 仓库',
          ApiConstants.USER_AGENT_HOMEPAGE
        )
        Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))
        this.buildAboutLinkBlock(
          '问题反馈 / Issues',
          '提交 Bug 报告、功能建议或兼容性问题',
          '前往 Issues',
          ApiConstants.REPO_ISSUES_URL
        )
        Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))
        this.buildAboutLinkBlock(
          'Bangumi 官网',
          this.session.settings.webBaseUrl(),
          '访问 Bangumi',
          this.session.settings.webBaseUrl()
        )
      }
      .width('100%')
      .padding(14)
      .backgroundColor($r('app.color.bg_surface_muted'))
      .borderRadius(DesignTokens.RADIUS_MD)
      .alignItems(HorizontalAlign.Start)

      // License
      Column({ space: 10 }) {
        Text('开源与许可证')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text(`${ApiConstants.LICENSE_ID}（${ApiConstants.LICENSE_SPDX}）`)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.session.accentStrongColor())
        Text('本项目采用 MIT + NO ANTHROPIC：在保留原始 MIT 条款的基础上附加 NA-1.1.471 限制条款。完整条款请以仓库 LICENSE 文件为准。')
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .lineHeight(18)
        Button('查看 LICENSE 全文', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
          .width('100%')
          .height(38)
          .fontSize(13)
          .fontColor(this.session.accentStrongColor())
          .onClick(() => {
            this.session.openExternalUrl(ApiConstants.REPO_LICENSE_URL);
          })
      }
      .width('100%')
      .padding(14)
      .backgroundColor($r('app.color.bg_surface_muted'))
      .borderRadius(DesignTokens.RADIUS_MD)
      .alignItems(HorizontalAlign.Start)

      // Acknowledgements
      Column({ space: 12 }) {
        Text('致谢说明')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        this.buildAboutLinkBlock(
          'czy0729/Bangumi',
          '信息架构与模块组织参考了该优秀开源项目',
          '访问 czy0729/Bangumi',
          ApiConstants.REF_CZY0729_URL
        )
        Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))
        this.buildAboutLinkBlock(
          'bangumi/api',
          'Bangumi 番组计划官方开放接口文档与数据规范',
          '访问 bangumi/api',
          ApiConstants.REF_BANGUMI_API_URL
        )
        Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))
        this.buildAboutLinkBlock(
          'Anitabi 圣地巡礼',
          '条目详情中的圣地巡礼地标与点位数据来源',
          '访问 Anitabi 官网',
          ApiConstants.REF_ANITABI_URL
        )
      }
      .width('100%')
      .padding(14)
      .backgroundColor($r('app.color.bg_surface_muted'))
      .borderRadius(DesignTokens.RADIUS_MD)
      .alignItems(HorizontalAlign.Start)

      // Disclaimer
      Column({ space: 8 }) {
        Text('隐私与免责声明')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        this.buildAboutBullet('所有数据均来自 Bangumi 等公开站点接口，本应用不提供任何形式的媒体下载、直接播放或内容修改功能。')
        this.buildAboutBullet('本应用不向任何第三方收集或上传用户信息；Access Token、网页 Cookie 与 WebDAV 凭据仅保存于本机应用沙箱。')
        this.buildAboutBullet('网页登录同步的 Cookie 仅对 Bangumi 官方域名（bgm.tv / bangumi.tv / chii.in）请求头携带，绝不发送至外部图床或更新接口。')
        this.buildAboutBullet('本项目代码仅供学习交流，不得用于商业用途；如涉及侵权请通过仓库 Issues 联系处理。')
      }
      .width('100%')
      .padding(14)
      .backgroundColor($r('app.color.bg_surface_muted'))
      .borderRadius(DesignTokens.RADIUS_MD)
      .alignItems(HorizontalAlign.Start)

      // Diagnostics copy helper
      Column({ space: 8 }) {
        Column({ space: 2 }) {
          Text('反馈诊断信息')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text('复制脱敏后的版本、系统基线、站点与外观状态，便于反馈问题（不包含 Token、Cookie、代理地址或密码）。')
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(18)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Button('复制脱敏环境信息', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
          .width('100%')
          .height(40)
          .fontSize(13)
          .fontColor($r('app.color.text_primary'))
          .onClick(() => {
            this.copyDiagnosticInfo();
          })
      }
      .width('100%')
      .padding(14)
      .backgroundColor($r('app.color.bg_surface_muted'))
      .borderRadius(DesignTokens.RADIUS_MD)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private buildAboutCard() {
    Row({ space: 14 }) {
      BgmAppIcon({ iconSize: 54, iconRadius: 15 })

      Column({ space: 4 }) {
        Row({ space: 8 }) {
          Text('BangumiArk')
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text(`v${HttpClient.getAppVersion()}`)
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.session.accentStrongColor())
            .backgroundColor(this.session.accentSoftColor())
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(4)
        }

        Text('HarmonyOS API 26 原生 ArkUI V2')
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
        Text('数据来源：Bangumi Open API 与 bgm.tv')
          .fontSize(11)
          .fontColor($r('app.color.text_tertiary'))
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(16)
        .fontColor([$r('app.color.text_tertiary')])
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      this.openSheet('about');
    })
  }

  private showAppearanceGroup(): boolean {
    return this.matchesFilter('外观 深色 浅色 主题色 配色 换肤 沉浸光感 档位 界面 密度 字号 隐藏 触感 震动 动效 减弱 半模态 高度');
  }

  private showLanguageGroup(): boolean {
    return this.matchesFilter('文字 语言 标题 中文 原名 双语 阅读 字号 长文 时间 相对 绝对');
  }

  private showFilterGroup(): boolean {
    return this.matchesFilter('内容 过滤 nsfw 敏感 屏蔽 关键词 超展开');
  }

  private showModuleGroup(): boolean {
    return this.matchesFilter('模块 发现 排行 导航 网格 条目 详情 预览 板块 左滑 时间胶囊 进度 格子 章节 未放送 超展开 启动 默认 记忆 页签');
  }

  private showSystemGroup(): boolean {
    return this.matchesFilter('系统 网络 代理 proxy 域名 bgm.tv 超时 诊断 连通 图片 清晰度 缓存 新鲜度 wifi cookie 搜索 历史');
  }

  private showAccountGroup(): boolean {
    return this.matchesFilter('同步 账户 账号 token 登录 绑定 json 备份 导出 导入 webdav 云同步 清除 危险');
  }

  build() {
    HdsNavDestination() {
      WithTheme({ theme: this.session.activeCustomTheme }) {
        Column() {
          List({ space: 8, scroller: this.scroller }) {
        // Native Search filter (czy0729/Bangumi pattern)
        ListItem() {
          Search({ value: this.searchKeyword, placeholder: '搜索设置（主题色、代理、屏蔽词）' })
            .width('100%')
            .height(40)
            .caretStyle({ color: this.session.accentColor() })
            .cancelButton({ style: CancelButtonStyle.INPUT })
            .onChange((val: string) => {
              this.searchKeyword = val;
            })
        }
        .padding({ left: this.pageMargin(), right: this.pageMargin(), top: 4, bottom: 4 })

        // Appearance Group
        if (this.showAppearanceGroup()) {
          ListItemGroup({ header: this.buildGroupHeader('外观') }) {
            ListItem() {
              Column() {
                if (this.matchesFilter('外观 深色 浅色 主题色 配色 换肤 沉浸光感 档位')) {
                  SettingsCategoryRow({
                    iconRes: $r('sys.symbol.paintpalette'),
                    title: '外观与主题色',
                    summary: `${this.colorModeSummary()} · 光感${this.materialSummary()}`,
                    showColorDot: true,
                    onTapRow: () => {
                      this.openSheet('theme');
                    }
                  })
                }
                if (this.matchesFilter('外观 深色 浅色 主题色 配色 换肤 沉浸光感 档位') &&
                  this.matchesFilter('界面 交互 密度 字号 隐藏 触感 震动 动效')) {
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 64, right: 16 })
                }
                if (this.matchesFilter('界面 交互 密度 字号 隐藏 触感 震动 动效')) {
                  SettingsCategoryRow({
                    iconRes: $r('sys.symbol.paintbrush'),
                    title: '界面与交互',
                    summary: `密度：${this.densitySummary()} · ${this.session.settings.autoHideBarsOnScroll ? '下滑隐藏已开启' : '常驻页签栏'}`,
                    onTapRow: () => {
                      this.openSheet('ui');
                    }
                  })
                }
              }
              .width('100%')
              .backgroundColor($r('app.color.bg_surface'))
              .borderRadius(DesignTokens.RADIUS_MD)
            }
            .padding({ left: this.pageMargin(), right: this.pageMargin() })
          }
        }

        // Language Group
        if (this.showLanguageGroup()) {
          ListItemGroup({ header: this.buildGroupHeader('文字与语言') }) {
            ListItem() {
              Column() {
                SettingsCategoryRow({
                  iconRes: $r('sys.symbol.textformat'),
                  title: '文字、阅读与时间',
                  summary: `${this.languageSummary()} · ${this.session.settings.timeDisplayMode === 'absolute' ? '绝对时间' : '相对时间'}`,
                  onTapRow: () => {
                    this.openSheet('language');
                  }
                })
              }
              .width('100%')
              .backgroundColor($r('app.color.bg_surface'))
              .borderRadius(DesignTokens.RADIUS_MD)
            }
            .padding({ left: this.pageMargin(), right: this.pageMargin() })
          }
        }

        // Content Preference / Filter Group
        if (this.showFilterGroup()) {
          ListItemGroup({ header: this.buildGroupHeader('内容偏好') }) {
            ListItem() {
              Column() {
                SettingsCategoryRow({
                  iconRes: $r('sys.symbol.eye_slash'),
                  title: 'NSFW 过滤与超展开屏蔽词',
                  summary: `${this.session.settings.filterNsfw ? '已过滤敏感条目' : '显示全部条目'} · 已屏蔽 ${this.session.settings.rakuenBlockedKeywords.length} 词`,
                  onTapRow: () => {
                    this.openSheet('filter');
                  }
                })
              }
              .width('100%')
              .backgroundColor($r('app.color.bg_surface'))
              .borderRadius(DesignTokens.RADIUS_MD)
            }
            .padding({ left: this.pageMargin(), right: this.pageMargin() })
          }
        }

        // Modules Group (Discover / TimeCapsule / Progress / Rakuen / Default Tab)
        if (this.showModuleGroup()) {
          ListItemGroup({ header: this.buildGroupHeader('页面模块') }) {
            ListItem() {
              Column() {
                if (this.matchesFilter('模块 发现 频道 基本功能 导航 网格 注目 排行 分类')) {
                  SettingsCategoryRow({
                    iconRes: $r('sys.symbol.flame'),
                    title: '发现与频道',
                    summary: this.discoverSummary(),
                    onTapRow: () => {
                      this.openSheet('discover');
                    }
                  })
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 64, right: 16 })
                }
                if (this.matchesFilter('模块 条目 详情 预览 板块 排序 左滑 日志 帖子 吐槽')) {
                  SettingsCategoryRow({
                    iconRes: $r('sys.symbol.doc_text'),
                    title: '条目详情页',
                    summary: this.subjectDetailSummary(),
                    onTapRow: () => {
                      this.openSheet('subject');
                    }
                  })
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 64, right: 16 })
                }
                if (this.matchesFilter('模块 时间胶囊 动态')) {
                  SettingsCategoryRow({
                    iconRes: $r('sys.symbol.worldclock'),
                    title: '时间胶囊',
                    summary: `默认动态：${this.capsuleTypeSummary()}`,
                    onTapRow: () => {
                      this.openSheet('capsule');
                    }
                  })
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 64, right: 16 })
                }
                if (this.matchesFilter('模块 进度 格子 章节 未放送')) {
                  SettingsCategoryRow({
                    iconRes: $r('sys.symbol.square_grid_2x2'),
                    title: '追番进度格子',
                    summary: `轻触：${this.episodeTapSummary()} · ${this.session.settings.showUnairedEpisodes ? '含未放送' : '仅已放送'}`,
                    onTapRow: () => {
                      this.openSheet('progress');
                    }
                  })
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 64, right: 16 })
                }
                if (this.matchesFilter('模块 超展开 频道 社区')) {
                  SettingsCategoryRow({
                    iconRes: $r('sys.symbol.message'),
                    title: '超展开社区',
                    summary: `默认频道：${this.rakuenChannelSummary()}`,
                    onTapRow: () => {
                      this.openSheet('rakuen');
                    }
                  })
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 64, right: 16 })
                }
                if (this.matchesFilter('模块 启动 默认 记忆 页签')) {
                  SettingsCategoryRow({
                    iconRes: $r('sys.symbol.star_circle_fill'),
                    title: '启动默认页签',
                    summary: this.session.settings.rememberLastTab
                      ? '冷启动记忆上次退出页签'
                      : `冷启动进入：${this.defaultTabSummary()}`,
                    onTapRow: () => {
                      this.openSheet('startup');
                    }
                  })
                }
              }
              .width('100%')
              .backgroundColor($r('app.color.bg_surface'))
              .borderRadius(DesignTokens.RADIUS_MD)
            }
            .padding({ left: this.pageMargin(), right: this.pageMargin() })
          }
        }

        // System & Network Group
        if (this.showSystemGroup()) {
          ListItemGroup({ header: this.buildGroupHeader('系统与网络') }) {
            ListItem() {
              Column() {
                if (this.matchesFilter('系统 网络 代理 proxy 域名 bgm.tv 诊断 连通')) {
                  SettingsCategoryRow({
                    iconRes: $r('sys.symbol.wifi'),
                    title: '网络代理与数据源',
                    summary: `${this.session.settings.proxyEnabled ? `代理 ${this.session.settings.proxyHost}:${this.session.settings.proxyPort}` : '直连模式'} · ${this.session.settings.siteDomain}`,
                    onTapRow: () => {
                      this.openSheet('network');
                    }
                  })
                }
                if (this.matchesFilter('系统 网络 代理 proxy 域名 bgm.tv 诊断 连通') &&
                  this.matchesFilter('图片 清晰度 缓存 搜索 历史')) {
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 64, right: 16 })
                }
                if (this.matchesFilter('图片 清晰度 缓存 搜索 历史')) {
                  SettingsCategoryRow({
                    iconRes: $r('sys.symbol.picture'),
                    title: '图片清晰度与缓存',
                    summary: `${this.imageQualitySummary()} · 内存 ${this.cachedImageCount} 张 (${this.formatStorageSize(this.cachedImageKb)}) · 缩略图 ${this.cachedImageDiskCount} 份 (${this.formatStorageSize(this.cachedImageDiskKb)}) · 原图 ${this.cachedOrigImageCount} 份 (${this.formatStorageSize(this.cachedOrigImageKb)})`,
                    onTapRow: () => {
                      this.openSheet('media_cache');
                    }
                  })
                }
              }
              .width('100%')
              .backgroundColor($r('app.color.bg_surface'))
              .borderRadius(DesignTokens.RADIUS_MD)
            }
            .padding({ left: this.pageMargin(), right: this.pageMargin() })
          }
        }

        // Sync & Account Group
        if (this.showAccountGroup()) {
          ListItemGroup({ header: this.buildGroupHeader('同步与账户') }) {
            ListItem() {
              Column() {
                if (this.matchesFilter('同步 账户 账号 token 登录 绑定')) {
                  SettingsCategoryRow({
                    iconRes: $r('sys.symbol.person_crop_circle_fill'),
                    title: 'Bangumi Access Token',
                    summary: this.session.isLoggedIn ? `已绑定：${this.session.currentUser.displayName()}` : '未绑定（仅使用本地追番）',
                    onTapRow: () => {
                      this.openSheet('token');
                    }
                  })
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 64, right: 16 })
                }
                if (this.matchesFilter('同步 json 备份 导出 导入 webdav 云同步')) {
                  SettingsCategoryRow({
                    iconRes: $r('sys.symbol.icloud'),
                    title: 'JSON 备份与 WebDAV 云同步',
                    summary: this.webDavUrlDraft.length > 0 ? '已配置 WebDAV 同步地址' : '支持 JSON 本地导出与 WebDAV 网盘同步',
                    onTapRow: () => {
                      this.openSheet('sync');
                    }
                  })
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 64, right: 16 })
                }
                if (this.matchesFilter('清除 危险 个人 数据 退出')) {
                  SettingsCategoryRow({
                    iconRes: $r('sys.symbol.trash'),
                    title: '清除本地个人数据',
                    summary: '退出账号并清空本地追番、搜索历史与缓存',
                    isDanger: true,
                    onTapRow: () => {
                      this.openSheet('danger');
                    }
                  })
                }
              }
              .width('100%')
              .backgroundColor($r('app.color.bg_surface'))
              .borderRadius(DesignTokens.RADIUS_MD)
            }
            .padding({ left: this.pageMargin(), right: this.pageMargin() })
          }
        }

        // About
        if (this.matchesFilter('关于 版本 bangumi api 开源 github 许可证 mitna 协议 致谢 免责 声明 anitabi czy0729 反馈 issues 作者 轻启 更新')) {
          ListItemGroup({ header: this.buildGroupHeader('关于') }) {
            ListItem() {
              this.buildAboutCard()
            }
            .padding({ left: this.pageMargin(), right: this.pageMargin() })
          }
        }
      }
          .width('100%')
          .height('100%')
          .clip(false)
          .cachedCount(3, true)
          .constraintSize({ maxWidth: DesignTokens.CONTENT_MAX_WIDTH_SETTINGS })
          .contentStartOffset(4)
          .contentEndOffset(DesignTokens.pageContentEndOffset(this.session.bottomAvoidHeight))
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
          .backgroundColor($r('app.color.bg_canvas'))
        }
        .width('100%')
        .height('100%')
        .clip(false)
        .alignItems(HorizontalAlign.Center)
        .backgroundColor($r('app.color.bg_canvas'))
        .bindSheet($$this.showCategorySheet, this.buildCategorySheetContainer(), {
          preferType: this.session.sheetPreferType(false),
          radius: ImmersiveHelper.buildSheetRadius(),
          detents: this.session.sheetDetentOrder(),
          dragBar: true,
          showClose: false,
          systemMaterial: ImmersiveHelper.buildSheetMaterial(this.session.settings.materialStyle),
          onDisappear: () => {
            this.showCategorySheet = false;
          }
        })
      }
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: true,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: '应用设置'
        }
      }
    })
    .bindToScrollable([this.scroller])
    .withTheme({ enableThemeColorMode: true })
    .backgroundColor($r('app.color.bg_canvas'))
    .onReady((ctx: NavDestinationContext) => {
      this.navPathStack = ctx.pathStack;
      this.syncDraftsFromStore();
    })
  }
}
