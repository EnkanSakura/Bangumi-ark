import { ApiConstants, SubjectTypeCode } from '../common/Constants';
import { ThemePalette } from '../common/ThemePalette';

export interface AppSettingsRaw {
  proxyEnabled?: boolean;
  proxyHost?: string;
  proxyPort?: number;
  filterNsfw?: boolean;
  siteDomain?: string;
  colorMode?: string;
  themeColorKey?: string;
  customThemeHex?: string;
  materialStyle?: string;
  autoHideBarsOnScroll?: boolean;
  titleLanguage?: string;
  densityMode?: string;
  enableGridHaptic?: boolean;
  defaultTabIndex?: number;
  episodeTapAction?: string;
  showUnairedEpisodes?: boolean;
  defaultRankSubjectType?: number;
  defaultRakuenFilter?: string;
  rakuenBlockedKeywords?: Array<string>;
  defaultCapsuleType?: string;
  imageQuality?: string;
  saveSearchHistory?: boolean;
  showBasicFunctionNav?: boolean;
  discoverBasicNavColumns?: number;
  discoverChannelOrder?: Array<string>;
  discoverEnabledChannels?: Array<string>;
  discoverFeaturedCountMode?: string;
  showChannelRank?: boolean;
  showChannelFriends?: boolean;
  showChannelBlogs?: boolean;
  showChannelTopics?: boolean;
  showChannelTags?: boolean;
  channelFriendFallbackToPublic?: boolean;
  favoriteCustomColors?: Array<string>;
}

export interface WebDavConfigRaw {
  serverUrl?: string;
  username?: string;
  password?: string;
  fileName?: string;
}

export class WebDavConfig {
  serverUrl: string = '';
  username: string = '';
  password: string = '';
  fileName: string = 'bangumi_hmos_backup.json';

  toJson(): string {
    const raw: WebDavConfigRaw = {
      serverUrl: this.serverUrl,
      username: this.username,
      password: this.password,
      fileName: this.fileName
    };
    return JSON.stringify(raw);
  }

  static fromJson(jsonStr: string): WebDavConfig {
    const cfg: WebDavConfig = new WebDavConfig();
    if (jsonStr.trim().length === 0) {
      return cfg;
    }
    try {
      const raw: WebDavConfigRaw = JSON.parse(jsonStr) as WebDavConfigRaw;
      cfg.serverUrl = raw.serverUrl ?? '';
      cfg.username = raw.username ?? '';
      cfg.password = raw.password ?? '';
      cfg.fileName = raw.fileName !== undefined && raw.fileName.trim().length > 0
        ? raw.fileName.trim()
        : 'bangumi_hmos_backup.json';
    } catch (e) {
      return cfg;
    }
    return cfg;
  }

  isConfigured(): boolean {
    const u: string = this.serverUrl.trim();
    return u.startsWith('http://') || u.startsWith('https://');
  }

  targetFileUrl(): string {
    let base: string = this.serverUrl.trim();
    while (base.endsWith('/')) {
      base = base.slice(0, base.length - 1);
    }
    const name: string = this.fileName.trim().length > 0 ? this.fileName.trim() : 'bangumi_hmos_backup.json';
    return `${base}/${name}`;
  }
}

@ObservedV2
export class AppSettings {
  @Trace proxyEnabled: boolean = false;
  @Trace proxyHost: string = ApiConstants.DEFAULT_PROXY_HOST;
  @Trace proxyPort: number = ApiConstants.DEFAULT_PROXY_PORT;
  @Trace filterNsfw: boolean = true;
  @Trace siteDomain: string = 'bgm.tv';

  @Trace colorMode: string = 'system';
  @Trace themeColorKey: string = ThemePalette.DEFAULT_KEY;
  @Trace customThemeHex: string = ThemePalette.DEFAULT_CUSTOM_HEX;
  @Trace materialStyle: string = 'thin';
  @Trace autoHideBarsOnScroll: boolean = true;
  @Trace titleLanguage: string = 'cn';
  @Trace densityMode: string = 'standard';
  @Trace enableGridHaptic: boolean = true;

  // Bangumi Workflow
  @Trace defaultTabIndex: number = 0;
  @Trace episodeTapAction: string = 'toggle';
  @Trace showUnairedEpisodes: boolean = true;
  @Trace defaultRankSubjectType: number = SubjectTypeCode.ANIME;
  @Trace defaultRakuenFilter: string = 'all';
  @Trace rakuenBlockedKeywords: Array<string> = [];
  @Trace defaultCapsuleType: string = 'all';

  @Trace imageQuality: string = 'auto';
  @Trace saveSearchHistory: boolean = true;

  // Discover & Channel settings
  @Trace showBasicFunctionNav: boolean = true;
  @Trace discoverBasicNavColumns: number = 5;
  @Trace discoverChannelOrder: Array<string> = ['anime', 'book', 'game', 'music', 'real'];
  @Trace discoverEnabledChannels: Array<string> = ['anime', 'book', 'game', 'music', 'real'];
  @Trace discoverFeaturedCountMode: string = 'auto';
  @Trace showChannelRank: boolean = true;
  @Trace showChannelFriends: boolean = true;
  @Trace showChannelBlogs: boolean = true;
  @Trace showChannelTopics: boolean = true;
  @Trace showChannelTags: boolean = true;
  @Trace channelFriendFallbackToPublic: boolean = true;

  // Favorite custom theme hex colors
  @Trace favoriteCustomColors: Array<string> = ['#39C5BB', '#F09199', '#7B5CE6'];

  resolveFeaturedCount(breakpoint: string): number {
    if (this.discoverFeaturedCountMode === '6') {
      return 6;
    }
    if (this.discoverFeaturedCountMode === '10') {
      return 10;
    }
    if (this.discoverFeaturedCountMode === '15') {
      return 15;
    }
    if (breakpoint === 'lg') {
      return 15;
    }
    if (breakpoint === 'md') {
      return 10;
    }
    return 6;
  }

  isChannelEnabled(slug: string): boolean {
    return this.discoverEnabledChannels.indexOf(slug) >= 0;
  }

  activeOrderedChannels(): string[] {
    const out: string[] = [];
    for (let i: number = 0; i < this.discoverChannelOrder.length; i++) {
      const slug: string = this.discoverChannelOrder[i];
      if (this.isChannelEnabled(slug) && out.indexOf(slug) < 0) {
        out.push(slug);
      }
    }
    return out;
  }

  toggleChannelEnabled(slug: string, enabled: boolean): void {
    const next: string[] = [];
    for (let i: number = 0; i < this.discoverEnabledChannels.length; i++) {
      const cur: string = this.discoverEnabledChannels[i];
      if (cur !== slug && next.indexOf(cur) < 0) {
        next.push(cur);
      }
    }
    if (enabled) {
      next.push(slug);
    }
    if (next.length === 0) {
      next.push(slug);
    }
    this.discoverEnabledChannels = next;
  }

  moveChannelOrder(slug: string, delta: number): void {
    const arr: string[] = this.discoverChannelOrder.slice();
    const idx: number = arr.indexOf(slug);
    const target: number = idx + delta;
    if (idx < 0 || target < 0 || target >= arr.length) {
      return;
    }
    const tmp: string = arr[idx];
    arr[idx] = arr[target];
    arr[target] = tmp;
    this.discoverChannelOrder = arr;
  }

  addFavoriteColor(hexInput: string): void {
    const norm: string = ThemePalette.normalizeHex(hexInput);
    if (norm.length !== 7) {
      return;
    }
    const next: string[] = [norm];
    for (let i: number = 0; i < this.favoriteCustomColors.length && next.length < 12; i++) {
      const cur: string = ThemePalette.normalizeHex(this.favoriteCustomColors[i]);
      if (cur.length === 7 && cur !== norm && next.indexOf(cur) < 0) {
        next.push(cur);
      }
    }
    this.favoriteCustomColors = next;
  }

  removeFavoriteColor(hexInput: string): void {
    const norm: string = ThemePalette.normalizeHex(hexInput);
    const next: string[] = [];
    for (let i: number = 0; i < this.favoriteCustomColors.length; i++) {
      const cur: string = ThemePalette.normalizeHex(this.favoriteCustomColors[i]);
      if (cur.length === 7 && cur !== norm && next.indexOf(cur) < 0) {
        next.push(cur);
      }
    }
    this.favoriteCustomColors = next;
  }

  webBaseUrl(): string {
    if (this.siteDomain === 'bangumi.tv' || this.siteDomain === 'chii.in' || this.siteDomain === 'bgm.tv') {
      return `https://${this.siteDomain}`;
    }
    return ApiConstants.WEB_BASE;
  }

  fontScale(): number {
    if (this.densityMode === 'compact') {
      return 0.92;
    }
    if (this.densityMode === 'comfortable') {
      return 1.08;
    }
    return 1.0;
  }

  scaledFont(baseSize: number): number {
    return Math.round(baseSize * this.fontScale());
  }

  cardPadding(): number {
    if (this.densityMode === 'compact') {
      return 12;
    }
    if (this.densityMode === 'comfortable') {
      return 20;
    }
    return 16;
  }

  listSpace(): number {
    if (this.densityMode === 'compact') {
      return 8;
    }
    if (this.densityMode === 'comfortable') {
      return 16;
    }
    return 12;
  }

  formatTitle(nameCn: string, nameOrig: string): string {
    const cn: string = nameCn.trim();
    const orig: string = nameOrig.trim();
    if (this.titleLanguage === 'original') {
      return orig.length > 0 ? orig : cn;
    }
    if (this.titleLanguage === 'bilingual') {
      if (cn.length > 0 && orig.length > 0 && cn !== orig) {
        return `${cn} / ${orig}`;
      }
      return cn.length > 0 ? cn : orig;
    }
    return cn.length > 0 ? cn : orig;
  }

  formatSubtitle(nameCn: string, nameOrig: string): string {
    const cn: string = nameCn.trim();
    const orig: string = nameOrig.trim();
    if (this.titleLanguage === 'bilingual') {
      return '';
    }
    if (this.titleLanguage === 'original') {
      return cn.length > 0 && cn !== orig ? cn : '';
    }
    return orig.length > 0 && orig !== cn ? orig : '';
  }

  isTopicBlocked(title: string, extraText: string): boolean {
    if (this.rakuenBlockedKeywords.length === 0) {
      return false;
    }
    const haystack: string = `${title} ${extraText}`.toLowerCase();
    for (let i = 0; i < this.rakuenBlockedKeywords.length; i++) {
      const kw: string = this.rakuenBlockedKeywords[i].trim().toLowerCase();
      if (kw.length > 0 && haystack.includes(kw)) {
        return true;
      }
    }
    return false;
  }

  toRaw(): AppSettingsRaw {
    const kws: Array<string> = [];
    for (let i = 0; i < this.rakuenBlockedKeywords.length; i++) {
      kws.push(this.rakuenBlockedKeywords[i]);
    }
    const raw: AppSettingsRaw = {
      proxyEnabled: this.proxyEnabled,
      proxyHost: this.proxyHost,
      proxyPort: this.proxyPort,
      filterNsfw: this.filterNsfw,
      siteDomain: this.siteDomain,
      colorMode: this.colorMode,
      themeColorKey: this.themeColorKey,
      customThemeHex: this.customThemeHex,
      materialStyle: this.materialStyle,
      autoHideBarsOnScroll: this.autoHideBarsOnScroll,
      titleLanguage: this.titleLanguage,
      densityMode: this.densityMode,
      enableGridHaptic: this.enableGridHaptic,
      defaultTabIndex: this.defaultTabIndex,
      episodeTapAction: this.episodeTapAction,
      showUnairedEpisodes: this.showUnairedEpisodes,
      defaultRankSubjectType: this.defaultRankSubjectType,
      defaultRakuenFilter: this.defaultRakuenFilter,
      rakuenBlockedKeywords: kws,
      defaultCapsuleType: this.defaultCapsuleType,
      imageQuality: this.imageQuality,
      saveSearchHistory: this.saveSearchHistory,
      showBasicFunctionNav: this.showBasicFunctionNav,
      discoverBasicNavColumns: this.discoverBasicNavColumns,
      discoverChannelOrder: this.discoverChannelOrder.slice(),
      discoverEnabledChannels: this.discoverEnabledChannels.slice(),
      discoverFeaturedCountMode: this.discoverFeaturedCountMode,
      showChannelRank: this.showChannelRank,
      showChannelFriends: this.showChannelFriends,
      showChannelBlogs: this.showChannelBlogs,
      showChannelTopics: this.showChannelTopics,
      showChannelTags: this.showChannelTags,
      channelFriendFallbackToPublic: this.channelFriendFallbackToPublic,
      favoriteCustomColors: this.favoriteCustomColors.slice()
    };
    return raw;
  }

  toJson(): string {
    return JSON.stringify(this.toRaw());
  }

  applyRaw(raw: AppSettingsRaw): void {
    this.proxyEnabled = raw.proxyEnabled ?? false;
    this.proxyHost = raw.proxyHost !== undefined && raw.proxyHost.trim().length > 0
      ? raw.proxyHost.trim()
      : ApiConstants.DEFAULT_PROXY_HOST;
    const port: number = raw.proxyPort ?? ApiConstants.DEFAULT_PROXY_PORT;
    this.proxyPort = port > 0 && port <= 65535 ? port : ApiConstants.DEFAULT_PROXY_PORT;
    this.filterNsfw = raw.filterNsfw ?? true;
    this.siteDomain = (raw.siteDomain === 'bangumi.tv' || raw.siteDomain === 'chii.in') ? raw.siteDomain : 'bgm.tv';

    this.colorMode = (raw.colorMode === 'light' || raw.colorMode === 'dark') ? raw.colorMode : 'system';
    this.themeColorKey = (raw.themeColorKey !== undefined && ThemePalette.isValidKey(raw.themeColorKey))
      ? raw.themeColorKey
      : ThemePalette.DEFAULT_KEY;
    const normalizedCustomHex: string = raw.customThemeHex !== undefined
      ? ThemePalette.normalizeHex(raw.customThemeHex)
      : '';
    this.customThemeHex = normalizedCustomHex.length === 7 ? normalizedCustomHex : ThemePalette.DEFAULT_CUSTOM_HEX;
    this.materialStyle = (raw.materialStyle === 'ultra_thin' || raw.materialStyle === 'regular' || raw.materialStyle === 'off')
      ? raw.materialStyle
      : 'thin';
    this.autoHideBarsOnScroll = raw.autoHideBarsOnScroll ?? true;
    this.titleLanguage = (raw.titleLanguage === 'original' || raw.titleLanguage === 'bilingual')
      ? raw.titleLanguage
      : 'cn';
    this.densityMode = (raw.densityMode === 'compact' || raw.densityMode === 'comfortable')
      ? raw.densityMode
      : 'standard';
    this.enableGridHaptic = raw.enableGridHaptic ?? true;

    const tabIdx: number = raw.defaultTabIndex ?? 0;
    this.defaultTabIndex = tabIdx >= 0 && tabIdx <= 4 ? tabIdx : 0;
    this.episodeTapAction = (raw.episodeTapAction === 'sheet' || raw.episodeTapAction === 'preview')
      ? raw.episodeTapAction
      : 'toggle';
    this.showUnairedEpisodes = raw.showUnairedEpisodes ?? true;
    const rankType: number = raw.defaultRankSubjectType ?? SubjectTypeCode.ANIME;
    this.defaultRankSubjectType = (rankType === 1 || rankType === 2 || rankType === 3 || rankType === 4 || rankType === 6)
      ? rankType
      : SubjectTypeCode.ANIME;
    this.defaultRakuenFilter = raw.defaultRakuenFilter ?? 'all';
    const nextKws: Array<string> = [];
    if (raw.rakuenBlockedKeywords !== undefined && Array.isArray(raw.rakuenBlockedKeywords)) {
      for (let i = 0; i < raw.rakuenBlockedKeywords.length; i++) {
        const kw: string = raw.rakuenBlockedKeywords[i].trim();
        if (kw.length > 0 && nextKws.indexOf(kw) < 0) {
          nextKws.push(kw);
        }
      }
    }
    this.rakuenBlockedKeywords = nextKws;
    this.defaultCapsuleType = raw.defaultCapsuleType ?? 'all';
    this.imageQuality = (raw.imageQuality === 'high' || raw.imageQuality === 'medium') ? raw.imageQuality : 'auto';
    this.saveSearchHistory = raw.saveSearchHistory ?? true;

    this.showBasicFunctionNav = raw.showBasicFunctionNav ?? true;
    this.discoverBasicNavColumns = raw.discoverBasicNavColumns === 4 ? 4 : 5;

    const validSlugs: string[] = ['anime', 'book', 'game', 'music', 'real'];
    const nextOrder: string[] = [];
    if (raw.discoverChannelOrder !== undefined && Array.isArray(raw.discoverChannelOrder)) {
      for (let i: number = 0; i < raw.discoverChannelOrder.length; i++) {
        const s: string = raw.discoverChannelOrder[i];
        if (validSlugs.indexOf(s) >= 0 && nextOrder.indexOf(s) < 0) {
          nextOrder.push(s);
        }
      }
    }
    for (let i: number = 0; i < validSlugs.length; i++) {
      if (nextOrder.indexOf(validSlugs[i]) < 0) {
        nextOrder.push(validSlugs[i]);
      }
    }
    this.discoverChannelOrder = nextOrder;

    const nextEnabled: string[] = [];
    if (raw.discoverEnabledChannels !== undefined && Array.isArray(raw.discoverEnabledChannels)) {
      for (let i: number = 0; i < raw.discoverEnabledChannels.length; i++) {
        const s: string = raw.discoverEnabledChannels[i];
        if (validSlugs.indexOf(s) >= 0 && nextEnabled.indexOf(s) < 0) {
          nextEnabled.push(s);
        }
      }
    }
    this.discoverEnabledChannels = nextEnabled.length > 0 ? nextEnabled : validSlugs.slice();

    const mode: string = raw.discoverFeaturedCountMode ?? 'auto';
    this.discoverFeaturedCountMode = (mode === '6' || mode === '10' || mode === '15') ? mode : 'auto';

    this.showChannelRank = raw.showChannelRank ?? true;
    this.showChannelFriends = raw.showChannelFriends ?? true;
    this.showChannelBlogs = raw.showChannelBlogs ?? true;
    this.showChannelTopics = raw.showChannelTopics ?? true;
    this.showChannelTags = raw.showChannelTags ?? true;
    this.channelFriendFallbackToPublic = raw.channelFriendFallbackToPublic ?? true;

    const nextFavs: string[] = [];
    if (raw.favoriteCustomColors !== undefined && Array.isArray(raw.favoriteCustomColors)) {
      for (let i: number = 0; i < raw.favoriteCustomColors.length && nextFavs.length < 12; i++) {
        const norm: string = ThemePalette.normalizeHex(raw.favoriteCustomColors[i]);
        if (norm.length === 7 && nextFavs.indexOf(norm) < 0) {
          nextFavs.push(norm);
        }
      }
    }
    this.favoriteCustomColors = nextFavs.length > 0 ? nextFavs : ['#39C5BB', '#F09199', '#7B5CE6'];
  }

  static fromJson(jsonStr: string): AppSettings {
    const cfg: AppSettings = new AppSettings();
    if (jsonStr.trim().length === 0) {
      return cfg;
    }
    try {
      const raw: AppSettingsRaw = JSON.parse(jsonStr) as AppSettingsRaw;
      cfg.applyRaw(raw);
    } catch (e) {
      return cfg;
    }
    return cfg;
  }
}