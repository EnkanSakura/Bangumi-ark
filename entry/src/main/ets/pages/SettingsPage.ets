import { SubHeaderV2, SubHeaderV2Title } from '@kit.ArkUI';
import {
  HdsColorPicker,
  HdsColorPickerTabType,
  HdsNavDestination,
  HdsNavDestinationTitleMode
} from '@kit.UIDesignKit';
import { ApiConstants, ChannelMeta, RouteNames, SubjectTypeCode } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import { AnimeSwatchItem, ContrastEvaluation, ThemeColorPreset, ThemePalette } from '../common/ThemePalette';
import { WebDavConfig } from '../model/AppSettings';
import { HttpClient, PingResult } from '../utils/HttpClient';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { ProxyImageLoader } from '../utils/ProxyImageLoader';
import { SyncActionResult, WebDavSyncService } from '../utils/WebDavSyncService';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { BgmNativeSegmentControl } from '../views/components/CommonComponents';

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

@ComponentV2
struct SettingsPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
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

  // Cache stats
  @Local cachedImageCount: number = 0;
  @Local cachedImageKb: number = 0;
  @Local cachedApiCount: number = 0;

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

  aboutToAppear(): void {
    this.syncDraftsFromStore();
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
      return '文字与标题语言';
    }
    if (this.activeSheetKey === 'filter') {
      return 'NSFW 过滤与屏蔽词';
    }
    if (this.activeSheetKey === 'discover') {
      return '发现与频道';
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
    const k: string = this.session.settings.defaultCapsuleType;
    if (k === 'say') {
      return '吐槽';
    }
    if (k === 'subject') {
      return '收藏';
    }
    if (k === 'progress') {
      return '进度';
    }
    if (k === 'blog') {
      return '日志';
    }
    return '全站';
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
    const keys: string[] = ['all', 'say', 'subject', 'progress', 'blog'];
    const idx: number = keys.indexOf(this.session.settings.defaultCapsuleType);
    return idx >= 0 ? idx : 0;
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

  private async handleRemoveFavoriteHex(hex: string): Promise<void> {
    this.session.settings.removeFavoriteColor(hex);
    await this.session.saveSettings();
    this.showToast(`已移除收藏色 ${hex}`);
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
    const jsonStr: string = this.session.exportBackupJson();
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
    const jsonStr: string = this.session.exportBackupJson();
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

      // Custom Hex Theme Color + WCAG Contrast Checker (strictly separated label / preview / input / action rows)
      Column({ space: 10 }) {
        Column({ space: 3 }) {
          Text('自定义十六进制主题色')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text('输入 6 位十六进制色值（如 #7B5CE6），实时校验 WCAG 对比度并自动校准深浅模式可读配色')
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

            Row({ space: 8 }) {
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
          .maxLength(7)
          .fontSize(14)
          .fontColor($r('app.color.text_primary'))
          .placeholderColor($r('app.color.text_tertiary'))
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .onChange((val: string) => {
            this.customHexDraft = val;
          })

        Button('应用自定义主题色', {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.EMPHASIZED
        })
          .width('100%')
          .height(40)
          .fontSize(14)
          .backgroundColor(this.session.accentColor())
          .enabled(this.customContrastEval().isValid)
          .onClick(() => {
            this.handleApplyCustomHex();
          })

        // Native API 26 HdsColorPicker entry
        Column({ space: 10 }) {
          Row() {
            Column({ space: 2 }) {
              Text('系统原生调色器 (HdsColorPicker)')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text('支持网格色板、光谱与滑块精细选色')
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
                  this.handleQuickPickHex(norm, '调色器色彩');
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
                if (next.length > 0) {
                  this.session.settings.favoriteCustomColors = next;
                  this.session.saveSettings();
                }
              }
            })
          }
          .width('100%')
          .padding(12)
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')

        // Curated Anime Swatches
        Column({ space: 8 }) {
          Text('常见二次元色板快捷点选')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))

          Grid() {
            ForEach(ThemePalette.ANIME_SWATCHES, (sw: AnimeSwatchItem) => {
              GridItem() {
                Column({ space: 4 }) {
                  Stack({ alignContent: Alignment.Center }) {
                    Column()
                      .width(26)
                      .height(26)
                      .borderRadius(13)
                      .backgroundColor(sw.hex)
                    if (this.session.settings.themeColorKey === ThemePalette.CUSTOM_KEY &&
                      this.session.settings.customThemeHex === sw.hex) {
                      SymbolGlyph($r('sys.symbol.checkmark'))
                        .fontSize(13)
                        .fontWeight(FontWeight.Bold)
                        .fontColor([Color.White])
                    }
                  }
                  Text(sw.name)
                    .fontSize(10)
                    .fontColor($r('app.color.text_secondary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .width('100%')
                .padding({ top: 7, bottom: 7, left: 2, right: 2 })
                .backgroundColor($r('app.color.bg_surface_muted'))
                .borderRadius(DesignTokens.RADIUS_XS)
                .alignItems(HorizontalAlign.Center)
                .onClick(() => {
                  this.handleQuickPickHex(sw.hex, sw.name);
                })
              }
            }, (sw: AnimeSwatchItem) => `asw_${sw.hex}`)
          }
          .columnsTemplate('1fr 1fr 1fr 1fr')
          .columnsGap(8)
          .rowsGap(8)
          .width('100%')
          .height(188)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        // Favorite Custom Hex Colors
        if (this.session.settings.favoriteCustomColors.length > 0) {
          Column({ space: 8 }) {
            Text(`历史自定义色收藏 (${this.session.settings.favoriteCustomColors.length})`)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))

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

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsSegmentBlock({
        title: '沉浸光感样式档位',
        desc: '控制标题栏、底部悬浮页签与半模态弹窗的原生系统光感材质通透度',
        labels: ['超薄', '轻薄', '标准', '关闭'],
        selectedIdx: this.materialStyleIndex(),
        trailingBadge: ImmersiveHelper.isImmersiveSupported() ? '硬件已支持' : '自动兼容',
        onSelect: (idx: number) => {
          const styles: string[] = ['ultra_thin', 'thin', 'regular', 'off'];
          this.session.settings.materialStyle = styles[idx] ?? 'thin';
          this.session.saveSettings();
        }
      })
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
  private buildCapsuleSheetBody() {
    Column({ space: 20 }) {
      SettingsSegmentBlock({
        title: '时间胶囊默认动态类型',
        desc: '进入「时间胶囊」页时默认展示的全站动态分类',
        labels: ['全站', '吐槽', '收藏', '进度', '日志'],
        selectedIdx: this.capsuleTypeIndex(),
        onSelect: (idx: number) => {
          const keys: string[] = ['all', 'say', 'subject', 'progress', 'blog'];
          this.session.settings.defaultCapsuleType = keys[idx] ?? 'all';
          this.session.saveSettings();
        }
      })
    }
    .width('100%')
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

      Column({ space: 10 }) {
        Column({ space: 3 }) {
          Text('图片与接口缓存')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text(`当前已缓存图片 ${this.cachedImageCount} 张 (${this.cachedImageKb} KB) · 请求记录 ${this.cachedApiCount} 次`)
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(18)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Button('一键清理图片与接口缓存', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
          .width('100%')
          .height(40)
          .fontSize(14)
          .onClick(() => {
            this.session.clearAllCaches();
            this.refreshCacheStats();
            this.showToast('已清理图片与接口缓存');
          })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

      SettingsToggleBlock({
        title: '记录本地搜索历史',
        desc: '关闭后搜索关键词将不再保存到本机',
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
            Image($r('app.media.icon'))
              .width(48)
              .height(48)
              .borderRadius(14)
              .objectFit(ImageFit.Cover)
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

        Button('导出 JSON 备份（复制并保存沙箱）', {
          type: ButtonType.Capsule,
          buttonStyle: ButtonStyleMode.EMPHASIZED
        })
          .width('100%')
          .height(40)
          .fontSize(14)
          .onClick(() => {
            this.handleExportBackup();
          })

        Button('从 JSON 导入恢复', {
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
          }
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 16, bottom: 32 })
      }
      .width('100%')
      .layoutWeight(1)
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

  @Builder
  private buildAboutCard() {
    Row({ space: 14 }) {
      Image($r('app.media.icon'))
        .width(54)
        .height(54)
        .borderRadius(15)
        .objectFit(ImageFit.Cover)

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

        Text('HarmonyOS API 26 原生 ArkUI V2 · 沉浸光感与主题换肤')
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
        Text('数据来源于 Bangumi Open API (api.bgm.tv) 与 bgm.tv')
          .fontSize(11)
          .fontColor($r('app.color.text_tertiary'))
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
  }

  private showAppearanceGroup(): boolean {
    return this.matchesFilter('外观 深色 浅色 主题色 配色 换肤 沉浸光感 档位 界面 密度 字号 隐藏 触感 震动');
  }

  private showLanguageGroup(): boolean {
    return this.matchesFilter('文字 语言 标题 中文 原名 双语');
  }

  private showFilterGroup(): boolean {
    return this.matchesFilter('内容 过滤 nsfw 敏感 屏蔽 关键词 超展开');
  }

  private showModuleGroup(): boolean {
    return this.matchesFilter('模块 发现 排行 时间胶囊 进度 格子 章节 未放送 超展开 启动 默认 页签');
  }

  private showSystemGroup(): boolean {
    return this.matchesFilter('系统 网络 代理 proxy 域名 bgm.tv 诊断 连通 图片 清晰度 缓存 搜索 历史');
  }

  private showAccountGroup(): boolean {
    return this.matchesFilter('同步 账户 账号 token 登录 绑定 json 备份 导出 导入 webdav 云同步 清除 危险');
  }

  build() {
    HdsNavDestination() {
      WithTheme({ theme: this.session.activeCustomTheme }) {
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
        .padding({ left: DesignTokens.pageMargin(this.session.breakpoint), right: DesignTokens.pageMargin(this.session.breakpoint), top: 4, bottom: 4 })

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
            .padding({ left: DesignTokens.pageMargin(this.session.breakpoint), right: DesignTokens.pageMargin(this.session.breakpoint) })
          }
        }

        // Language Group
        if (this.showLanguageGroup()) {
          ListItemGroup({ header: this.buildGroupHeader('文字与语言') }) {
            ListItem() {
              Column() {
                SettingsCategoryRow({
                  iconRes: $r('sys.symbol.textformat'),
                  title: '条目标题语言',
                  summary: this.languageSummary(),
                  onTapRow: () => {
                    this.openSheet('language');
                  }
                })
              }
              .width('100%')
              .backgroundColor($r('app.color.bg_surface'))
              .borderRadius(DesignTokens.RADIUS_MD)
            }
            .padding({ left: DesignTokens.pageMargin(this.session.breakpoint), right: DesignTokens.pageMargin(this.session.breakpoint) })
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
            .padding({ left: DesignTokens.pageMargin(this.session.breakpoint), right: DesignTokens.pageMargin(this.session.breakpoint) })
          }
        }

        // Modules Group (Discover / TimeCapsule / Progress / Rakuen / Default Tab)
        if (this.showModuleGroup()) {
          ListItemGroup({ header: this.buildGroupHeader('页面模块') }) {
            ListItem() {
              Column() {
                if (this.matchesFilter('模块 发现 频道 基本功能 注目 排行 分类')) {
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
                if (this.matchesFilter('模块 启动 默认 页签')) {
                  SettingsCategoryRow({
                    iconRes: $r('sys.symbol.star_circle_fill'),
                    title: '启动默认页签',
                    summary: `冷启动进入：${this.defaultTabSummary()}`,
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
            .padding({ left: DesignTokens.pageMargin(this.session.breakpoint), right: DesignTokens.pageMargin(this.session.breakpoint) })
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
                    summary: `${this.imageQualitySummary()} · 缓存 ${this.cachedImageCount} 张 (${this.cachedImageKb} KB)`,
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
            .padding({ left: DesignTokens.pageMargin(this.session.breakpoint), right: DesignTokens.pageMargin(this.session.breakpoint) })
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
            .padding({ left: DesignTokens.pageMargin(this.session.breakpoint), right: DesignTokens.pageMargin(this.session.breakpoint) })
          }
        }

        // About
        if (this.matchesFilter('关于 版本 bangumi api')) {
          ListItemGroup({ header: this.buildGroupHeader('关于') }) {
            ListItem() {
              this.buildAboutCard()
            }
            .padding({ left: DesignTokens.pageMargin(this.session.breakpoint), right: DesignTokens.pageMargin(this.session.breakpoint) })
          }
        }
      }
      .width('100%')
      .height('100%')
      .clip(false)
      .cachedCount(3, true)
      .constraintSize({ maxWidth: 860 })
      .contentStartOffset(4)
      .contentEndOffset(DesignTokens.pageContentEndOffset(this.session.bottomAvoidHeight))
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .backgroundColor($r('app.color.bg_canvas'))
      .bindSheet(this.showCategorySheet, this.buildCategorySheetContainer(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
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
