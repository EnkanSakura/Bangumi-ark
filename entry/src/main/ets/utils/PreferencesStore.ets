import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const LOG_DOMAIN: number = 0x0B60;
const LOG_TAG: string = 'BgmPrefsStore';
const STORE_NAME: string = 'bangumi_hmos_prefs';

export class PrefKeys {
  static readonly ACCESS_TOKEN: string = 'access_token';
  static readonly CACHED_USER: string = 'cached_user_json';
  static readonly SEARCH_HISTORY: string = 'search_history_json';
  static readonly LOCAL_TRACKED: string = 'local_tracked_json';
  static readonly PROXY_ENABLED: string = 'proxy_enabled';
  static readonly PROXY_HOST: string = 'proxy_host';
  static readonly PROXY_PORT: string = 'proxy_port';
  static readonly APP_SETTINGS: string = 'app_settings_json';
  static readonly WEBDAV_CONFIG: string = 'webdav_config_json';
  static readonly WEB_COOKIE: string = 'bgm_web_cookie';
  static readonly LAST_TAB_INDEX: string = 'last_tab_index';
}

export class PreferencesStore {
  private static prefInstance: preferences.Preferences | null = null;
  private static filesDirPath: string = '';

  static async init(context: common.UIAbilityContext): Promise<void> {
    PreferencesStore.filesDirPath = context.filesDir;
    if (PreferencesStore.prefInstance !== null) {
      return;
    }
    try {
      PreferencesStore.prefInstance = await preferences.getPreferences(context, STORE_NAME);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.error(LOG_DOMAIN, LOG_TAG, 'Failed to init preferences: %{public}s', err.message ?? '');
    }
  }

  static getFilesDir(): string {
    return PreferencesStore.filesDirPath;
  }

  static getString(key: string, defaultValue: string = ''): string {
    if (PreferencesStore.prefInstance === null) {
      return defaultValue;
    }
    try {
      const val: preferences.ValueType = PreferencesStore.prefInstance.getSync(key, defaultValue);
      return typeof val === 'string' ? val : defaultValue;
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'getString failed for %{public}s: %{public}s', key, err.message ?? '');
      return defaultValue;
    }
  }

  static async putString(key: string, value: string): Promise<void> {
    if (PreferencesStore.prefInstance === null) {
      return;
    }
    try {
      PreferencesStore.prefInstance.putSync(key, value);
      await PreferencesStore.prefInstance.flush();
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'putString failed for %{public}s: %{public}s', key, err.message ?? '');
    }
  }

  static async remove(key: string): Promise<void> {
    if (PreferencesStore.prefInstance === null) {
      return;
    }
    try {
      PreferencesStore.prefInstance.deleteSync(key);
      await PreferencesStore.prefInstance.flush();
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'remove failed for %{public}s: %{public}s', key, err.message ?? '');
    }
  }
}