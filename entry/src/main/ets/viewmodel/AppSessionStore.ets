import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { ColorMetrics, CustomTheme, ThemeControl, window } from '@kit.ArkUI';
import { deviceInfo } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { UserProfile } from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { AppSettings, WebDavConfig } from '../model/AppSettings';
import { PreferencesStore, PrefKeys } from '../utils/PreferencesStore';
import { ProxyImageLoader } from '../utils/ProxyImageLoader';
import { HttpClient } from '../utils/HttpClient';
import { ResponseCacheStore } from '../utils/ResponseCacheStore';
import { BackupCodec, BackupPayload } from '../utils/WebDavSyncService';
import { ApiConstants } from '../common/Constants';
import { ThemePalette } from '../common/ThemePalette';

const LOG_DOMAIN: number = 0x0B60;
const LOG_TAG: string = 'BgmSession';

interface CachedUserRaw {
  id?: number;
  username?: string;
  nickname?: string;
  sign?: string;
  avatarUrl?: string;
}

@ObservedV2
export class AppSessionStore {
  private static instance: AppSessionStore | null = null;
  private abilityContext: common.UIAbilityContext | null = null;
  private mainWindow: window.Window | null = null;

  @Trace isLoggedIn: boolean = false;
  @Trace accessToken: string = '';
  @Trace webCookie: string = '';
  @Trace hasWebCookie: boolean = false;
  @Trace currentUser: UserProfile = new UserProfile();
  @Trace settings: AppSettings = new AppSettings();
  @Trace topAvoidHeight: number = 36;
  @Trace bottomAvoidHeight: number = 24;
  @Trace windowWidthVp: number = 390;
  @Trace breakpoint: string = 'sm';
  @Trace progressVersion: number = 0;
  @Trace settingsVersion: number = 0;
  @Trace barsHidden: boolean = false;
  @Trace isSystemDark: boolean = false;
  @Trace activeCustomTheme: CustomTheme = ThemePalette.buildCustomTheme(ThemePalette.DEFAULT_KEY);

  attachAbility(context: common.UIAbilityContext, win: window.Window | null): void {
    this.abilityContext = context;
    if (win !== null) {
      this.mainWindow = win;
    }
    this.applyColorMode(this.settings.colorMode);
    this.applyThemeColor(this.settings.themeColorKey);
  }

  attachWindow(win: window.Window): void {
    this.mainWindow = win;
    this.syncSystemBarColor();
    this.applyDefaultTheme();
  }

  applyThemeColor(key: string): void {
    const resolved: string = ThemePalette.isValidKey(key) ? key : ThemePalette.DEFAULT_KEY;
    this.settings.themeColorKey = resolved;
    this.activeCustomTheme = ThemePalette.buildCustomTheme(resolved, this.settings.customThemeHex);
    this.applyDefaultTheme();
  }

  applyDefaultTheme(): void {
    try {
      ThemeControl.setDefaultTheme(this.activeCustomTheme);
    } catch (e) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'ThemeControl.setDefaultTheme skipped before ArkUI init');
    }
  }

  accentColor(): string {
    return ThemePalette.primaryHex(this.settings.themeColorKey, this.isEffectiveDarkMode(), this.settings.customThemeHex);
  }

  accentStrongColor(): string {
    return ThemePalette.strongHex(this.settings.themeColorKey, this.isEffectiveDarkMode(), this.settings.customThemeHex);
  }

  accentSoftColor(): string {
    return ThemePalette.softHex(this.settings.themeColorKey, this.isEffectiveDarkMode(), this.settings.customThemeHex);
  }

  accentColorMetrics(): ColorMetrics {
    return ThemePalette.primaryColorMetrics(this.settings.themeColorKey, this.isEffectiveDarkMode(), this.settings.customThemeHex);
  }

  isEffectiveDarkMode(): boolean {
    if (this.settings.colorMode === 'dark') {
      return true;
    }
    if (this.settings.colorMode === 'light') {
      return false;
    }
    return this.isSystemDark;
  }

  updateSystemColorMode(colorMode: ConfigurationConstant.ColorMode | undefined): void {
    if (colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK) {
      this.isSystemDark = true;
    } else if (colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT) {
      this.isSystemDark = false;
    }
    this.syncSystemBarColor();
  }

  applyColorMode(mode: string): void {
    const normalized: string = (mode === 'light' || mode === 'dark') ? mode : 'system';
    this.settings.colorMode = normalized;
    if (this.abilityContext !== null) {
      try {
        let target: ConfigurationConstant.ColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
        if (normalized === 'light') {
          target = ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
        } else if (normalized === 'dark') {
          target = ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
        }
        this.abilityContext.getApplicationContext().setColorMode(target);
      } catch (e) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'applyColorMode failed');
      }
    }
    this.syncSystemBarColor();
  }

  syncSystemBarColor(): void {
    if (this.mainWindow === null || deviceInfo.deviceType === '2in1') {
      return;
    }
    const dark: boolean = this.isEffectiveDarkMode();
    try {
      this.mainWindow.setWindowSystemBarProperties({
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000',
        statusBarContentColor: dark ? '#F2F2F5' : '#222024',
        navigationBarContentColor: dark ? '#F2F2F5' : '#222024'
      }).catch(() => {
        // Ignore on unsupported devices
      });
    } catch (e) {
      // Ignore
    }
  }

  setBarsHidden(hidden: boolean): void {
    if (!this.settings.autoHideBarsOnScroll) {
      if (this.barsHidden) {
        this.barsHidden = false;
      }
      return;
    }
    if (this.barsHidden !== hidden) {
      this.barsHidden = hidden;
    }
  }

  isWideScreen(): boolean {
    return this.breakpoint === 'md' || this.breakpoint === 'lg';
  }

  isLargeScreen(): boolean {
    return this.breakpoint === 'lg';
  }

  updateWindowWidth(widthVp: number): void {
    if (widthVp <= 0) {
      return;
    }
    this.windowWidthVp = widthVp;
    if (widthVp >= 840) {
      this.breakpoint = 'lg';
    } else if (widthVp >= 600) {
      this.breakpoint = 'md';
    } else {
      this.breakpoint = 'sm';
    }
  }

  static getInstance(): AppSessionStore {
    if (AppSessionStore.instance === null) {
      AppSessionStore.instance = new AppSessionStore();
    }
    return AppSessionStore.instance;
  }

  restoreFromStorage(): void {
    const savedSettingsJson: string = PreferencesStore.getString(PrefKeys.APP_SETTINGS, '');
    if (savedSettingsJson.length > 0) {
      const loaded: AppSettings = AppSettings.fromJson(savedSettingsJson);
      this.settings.applyRaw(loaded.toRaw());
    }
    // Sync legacy proxy keys if present
    const legacyProxyEnabled: string = PreferencesStore.getString(PrefKeys.PROXY_ENABLED, '');
    if (legacyProxyEnabled.length > 0) {
      this.settings.proxyEnabled = legacyProxyEnabled === '1';
      const legacyHost: string = PreferencesStore.getString(PrefKeys.PROXY_HOST, ApiConstants.DEFAULT_PROXY_HOST);
      const legacyPort: number = Number.parseInt(
        PreferencesStore.getString(PrefKeys.PROXY_PORT, `${ApiConstants.DEFAULT_PROXY_PORT}`),
        10
      );
      this.settings.proxyHost = legacyHost.trim().length > 0 ? legacyHost.trim() : ApiConstants.DEFAULT_PROXY_HOST;
      this.settings.proxyPort = (!Number.isNaN(legacyPort) && legacyPort > 0 && legacyPort <= 65535)
        ? legacyPort
        : ApiConstants.DEFAULT_PROXY_PORT;
    }

    const savedToken: string = PreferencesStore.getString(PrefKeys.ACCESS_TOKEN, '');
    const savedUserJson: string = PreferencesStore.getString(PrefKeys.CACHED_USER, '');
    if (savedToken.length > 0 && savedUserJson.length > 0) {
      try {
        const raw: CachedUserRaw = JSON.parse(savedUserJson) as CachedUserRaw;
        const profile: UserProfile = new UserProfile();
        profile.id = raw.id ?? 0;
        profile.username = raw.username ?? '';
        profile.nickname = raw.nickname ?? '';
        profile.sign = raw.sign ?? '';
        profile.avatarUrl = raw.avatarUrl ?? '';
        if (profile.username.length > 0) {
          this.accessToken = savedToken;
          this.currentUser = profile;
          this.isLoggedIn = true;
        }
      } catch (e) {
        this.isLoggedIn = false;
      }
    }
    this.applyColorMode(this.settings.colorMode);
    this.applyThemeColor(this.settings.themeColorKey);
    HttpClient.setTimeouts(this.settings.connectTimeoutSec, this.settings.readTimeoutSec);
    const savedCookie: string = PreferencesStore.getString(PrefKeys.WEB_COOKIE, '').trim();
    this.webCookie = savedCookie;
    this.hasWebCookie = savedCookie.length > 0;
    this.settingsVersion = this.settingsVersion + 1;
  }

  async saveWebCookie(cookie: string): Promise<void> {
    const trimmed: string = cookie.trim();
    this.webCookie = trimmed;
    this.hasWebCookie = trimmed.length > 0;
    if (trimmed.length > 0) {
      await PreferencesStore.putString(PrefKeys.WEB_COOKIE, trimmed);
    } else {
      await PreferencesStore.remove(PrefKeys.WEB_COOKIE);
    }
    this.settingsVersion = this.settingsVersion + 1;
  }

  async clearWebCookie(): Promise<void> {
    await this.saveWebCookie('');
  }

  async saveSettings(): Promise<void> {
    await PreferencesStore.putString(PrefKeys.APP_SETTINGS, this.settings.toJson());
    await PreferencesStore.putString(PrefKeys.PROXY_ENABLED, this.settings.proxyEnabled ? '1' : '0');
    await PreferencesStore.putString(PrefKeys.PROXY_HOST, this.settings.proxyHost);
    await PreferencesStore.putString(PrefKeys.PROXY_PORT, `${this.settings.proxyPort}`);
    if (!this.settings.autoHideBarsOnScroll) {
      this.barsHidden = false;
    }
    this.applyColorMode(this.settings.colorMode);
    this.applyThemeColor(this.settings.themeColorKey);
    HttpClient.setTimeouts(this.settings.connectTimeoutSec, this.settings.readTimeoutSec);
    this.settingsVersion = this.settingsVersion + 1;
  }

  getLastTabIndex(): number {
    const raw: string = PreferencesStore.getString(PrefKeys.LAST_TAB_INDEX, '0');
    const idx: number = Number.parseInt(raw, 10);
    return (!Number.isNaN(idx) && idx >= 0 && idx <= 4) ? idx : 0;
  }

  async saveLastTabIndex(index: number): Promise<void> {
    if (index < 0 || index > 4) {
      return;
    }
    await PreferencesStore.putString(PrefKeys.LAST_TAB_INDEX, `${index}`);
  }

  getSearchHistoryCount(): number {
    const raw: string = PreferencesStore.getString(PrefKeys.SEARCH_HISTORY, '[]');
    try {
      const arr: string[] = JSON.parse(raw) as string[];
      return Array.isArray(arr) ? arr.length : 0;
    } catch (e) {
      return 0;
    }
  }

  exportSettingsOnlyJson(): string {
    return BackupCodec.buildSettingsOnlyJson(this.settings);
  }

  clearImageCache(): void {
    ProxyImageLoader.clearCache();
    this.settingsVersion = this.settingsVersion + 1;
  }

  clearApiJsonCache(): void {
    HttpClient.resetApiCacheCount();
    ResponseCacheStore.clearAll();
    this.settingsVersion = this.settingsVersion + 1;
  }

  loadWebDavConfig(): WebDavConfig {
    const raw: string = PreferencesStore.getString(PrefKeys.WEBDAV_CONFIG, '');
    return WebDavConfig.fromJson(raw);
  }

  async saveWebDavConfig(cfg: WebDavConfig): Promise<void> {
    await PreferencesStore.putString(PrefKeys.WEBDAV_CONFIG, cfg.toJson());
  }

  exportBackupJson(): string {
    const localTracked: string = PreferencesStore.getString(PrefKeys.LOCAL_TRACKED, '[]');
    const searchHistory: string = PreferencesStore.getString(PrefKeys.SEARCH_HISTORY, '[]');
    return BackupCodec.buildBackupJson(this.settings, localTracked, searchHistory);
  }

  async importBackupJson(rawJson: string): Promise<string> {
    const payload: BackupPayload | null = BackupCodec.parseBackupJson(rawJson);
    if (payload === null) {
      return 'JSON 格式无效，请粘贴由本应用导出的备份内容';
    }
    if (payload.settings !== undefined) {
      this.settings.applyRaw(payload.settings);
      await this.saveSettings();
    }
    if (payload.localTracked !== undefined && payload.localTracked.length > 0) {
      await PreferencesStore.putString(PrefKeys.LOCAL_TRACKED, payload.localTracked);
      this.notifyProgressChanged();
    }
    if (payload.searchHistory !== undefined && payload.searchHistory.length > 0) {
      await PreferencesStore.putString(PrefKeys.SEARCH_HISTORY, payload.searchHistory);
    }
    return '';
  }

  async clearSearchHistory(): Promise<void> {
    await PreferencesStore.remove(PrefKeys.SEARCH_HISTORY);
    this.settingsVersion = this.settingsVersion + 1;
  }

  clearAllCaches(): void {
    ProxyImageLoader.clearCache();
    HttpClient.resetApiCacheCount();
    ResponseCacheStore.clearAll();
    this.settingsVersion = this.settingsVersion + 1;
  }

  sheetDetentOrder(): [SheetSize, SheetSize] {
    return this.settings.isMediumSheetDefault()
      ? [SheetSize.MEDIUM, SheetSize.LARGE]
      : [SheetSize.LARGE, SheetSize.MEDIUM];
  }

  async clearAllPersonalData(): Promise<void> {
    await this.logout();
    await this.clearWebCookie();
    await PreferencesStore.remove(PrefKeys.LOCAL_TRACKED);
    await PreferencesStore.remove(PrefKeys.SEARCH_HISTORY);
    ProxyImageLoader.clearCache();
    HttpClient.resetApiCacheCount();
    this.notifyProgressChanged();
    this.settingsVersion = this.settingsVersion + 1;
  }

  async loginWithToken(tokenInput: string): Promise<string> {
    const trimmed: string = tokenInput.trim();
    if (trimmed.length === 0) {
      return '请输入 Bangumi Personal Access Token';
    }
    const res: RepoResponse<UserProfile | null> = await BangumiRepository.fetchMe(trimmed);
    if (!res.ok || res.data === null) {
      return res.errorMessage.length > 0 ? res.errorMessage : 'Token 校验失败';
    }
    this.accessToken = trimmed;
    this.currentUser = res.data;
    this.isLoggedIn = true;
    await PreferencesStore.putString(PrefKeys.ACCESS_TOKEN, trimmed);
    await PreferencesStore.putString(PrefKeys.CACHED_USER, JSON.stringify(res.data));
    this.notifyProgressChanged();
    return '';
  }

  async logout(): Promise<void> {
    this.isLoggedIn = false;
    this.accessToken = '';
    this.currentUser = new UserProfile();
    await PreferencesStore.remove(PrefKeys.ACCESS_TOKEN);
    await PreferencesStore.remove(PrefKeys.CACHED_USER);
    this.notifyProgressChanged();
  }

  notifyProgressChanged(): void {
    this.progressVersion = this.progressVersion + 1;
  }

  updateAvoidHeights(topVp: number, bottomVp: number): void {
    if (topVp >= 0) {
      this.topAvoidHeight = topVp;
    }
    if (bottomVp >= 0) {
      this.bottomAvoidHeight = bottomVp;
    }
  }

  openExternalUrl(url: string): boolean {
    if (this.abilityContext === null || url.trim().length === 0) {
      return false;
    }
    try {
      this.abilityContext.startAbility({
        action: 'ohos.want.action.viewData',
        entities: ['entity.system.browsable'],
        uri: url.trim()
      }).catch(() => {
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'openExternalUrl rejected');
      });
      return true;
    } catch (e) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'openExternalUrl failed');
      return false;
    }
  }
}