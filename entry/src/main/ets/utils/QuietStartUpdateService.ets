import { bundleManager, common, Want } from '@kit.AbilityKit';
import { UIContext } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { http } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ApiConstants } from '../common/Constants';
import { HttpClient } from './HttpClient';

const LOG_DOMAIN: number = 0x0B60;
const LOG_TAG: string = 'BgmQuietStart';
const MAX_VERSION_CODE: number = 2147483647;
const CONNECT_TIMEOUT_MS: number = 4000;
const READ_TIMEOUT_MS: number = 6000;
const MAX_NOTES_LENGTH: number = 140;
const MAX_VERSION_LABEL_LENGTH: number = 40;

export interface QuietStartUpdateOffer {
  version_code: number;
  version_name: string;
  notes: string;
  uri: string;
  intent: string;
  source_repo: string;
  tag: string;
  published_at?: string;
}

interface QuietStartUpdateData {
  app_id: number;
  bundle_name: string;
  current_version_code: number;
  channel: string;
  has_update: boolean;
  update: QuietStartUpdateOffer | null;
}

interface QuietStartUpdateResponse {
  ok: boolean;
  data: QuietStartUpdateData;
}

export interface QuietStartCheckOutcome {
  /** Outcome status: latest, update, error, busy, or cancelled. */
  status: string;
  message: string;
  offer: QuietStartUpdateOffer | null;
}

/**
 * Pure helper: build QuietStart update-check URL following https://quietstart.store/developer.
 */
export function buildQuietStartCheckUrl(
  appId: number,
  bundleName: string,
  versionCode: number,
  channel: string = ApiConstants.QUIETSTART_CHANNEL
): string {
  return `${ApiConstants.QUIETSTART_API_BASE}/api/v1/apps/${appId}/update-check` +
    `?bundle_name=${encodeURIComponent(bundleName)}` +
    `&version_code=${versionCode}&channel=${encodeURIComponent(channel)}`;
}

/**
 * Pure helper: strictly validate QuietStart update-check JSON response per official manual.
 * Returns null when up to date, a validated QuietStartUpdateOffer when an update exists,
 * or throws an Error on malformed or mismatched payloads.
 */
export function parseQuietStartUpdateResponse(
  jsonText: string,
  expectedAppId: number,
  expectedBundleName: string,
  currentVersionCode: number,
  expectedChannel: string = ApiConstants.QUIETSTART_CHANNEL
): QuietStartUpdateOffer | null {
  const body: QuietStartUpdateResponse = JSON.parse(jsonText) as QuietStartUpdateResponse;
  const data: QuietStartUpdateData | undefined = body.data;
  if (
    body.ok !== true ||
    data === undefined ||
    data === null ||
    data.app_id !== expectedAppId ||
    data.bundle_name !== expectedBundleName ||
    data.current_version_code !== currentVersionCode ||
    data.channel !== expectedChannel
  ) {
    throw new Error('应用信息不匹配');
  }
  if (data.has_update === false && data.update === null) {
    return null;
  }
  const offer: QuietStartUpdateOffer | null = data.update;
  const expectedUri: string = `qingqi-installer://app/${expectedAppId}?preview=${expectedChannel === 'preview' ? '1' : '0'}`;
  if (
    offer === null ||
    data.has_update !== true ||
    offer.uri !== expectedUri ||
    !Number.isSafeInteger(offer.version_code) ||
    offer.version_code <= currentVersionCode ||
    offer.version_code > MAX_VERSION_CODE ||
    typeof offer.intent !== 'string' ||
    !/^v1:\d+:\d+:[a-f0-9]{32}$/.test(offer.intent) ||
    !offer.intent.startsWith(`v1:${currentVersionCode}:${offer.version_code}:`)
  ) {
    throw new Error('更新信息不匹配');
  }
  return offer;
}

/**
 * Pure helper: build validated release web URL used only when QuietStart is not installed.
 */
export function buildQuietStartReleasePageUrl(offer: QuietStartUpdateOffer): string {
  const repo: string = offer.source_repo || '';
  const tag: string = offer.tag || '';
  if (
    !/^(gitee\.com\/)?[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/.test(repo) ||
    repo.split('/').some((part: string): boolean => part === '.' || part === '..') ||
    tag.length === 0 ||
    tag === '.' ||
    tag === '..'
  ) {
    throw new Error('缺少有效的发布信息');
  }
  const base: string = repo.startsWith('gitee.com/') ? `https://${repo}` : `https://github.com/${repo}`;
  return `${base}/releases/tag/${encodeURIComponent(tag)}`;
}

/**
 * Pure helper: format the update confirmation dialog message.
 */
export function buildQuietStartDialogMessage(offer: QuietStartUpdateOffer): string {
  const rawVersion: string = (offer.version_name ?? '').length > 0
    ? offer.version_name
    : `${offer.version_code}`;
  const version: string = rawVersion.slice(0, MAX_VERSION_LABEL_LENGTH);
  const notes: string = (offer.notes ?? '').trim().slice(0, MAX_NOTES_LENGTH);
  if (notes.length > 0) {
    return `版本 ${version}\n\n${notes}`;
  }
  return `版本 ${version}`;
}

/**
 * Pure helper: construct the official HarmonyOS Want payload to launch QuietStart updater.
 */
export function buildQuietStartInstallerWant(offer: QuietStartUpdateOffer): Want {
  const want: Want = {
    bundleName: ApiConstants.QUIETSTART_BUNDLE_NAME,
    abilityName: ApiConstants.QUIETSTART_ABILITY_NAME,
    action: 'ohos.want.action.viewData',
    uri: offer.uri,
    parameters: {
      'quietstart.update': offer.intent
    }
  };
  return want;
}

/**
 * QuietStart (轻启商店) version check and in-app updater coordinator (app_id = 920).
 * Keeps startup check strictly once per process and isolated from manual checks in Settings.
 */
export class QuietStartUpdateService {
  private static startupChecked: boolean = false;
  private static startupBusy: boolean = false;
  private static startupGen: number = 0;
  private static manualBusy: boolean = false;
  private static manualGen: number = 0;

  static cancelStartup(): void {
    QuietStartUpdateService.startupGen += 1;
    QuietStartUpdateService.startupBusy = false;
  }

  static cancelManual(): void {
    QuietStartUpdateService.manualGen += 1;
    QuietStartUpdateService.manualBusy = false;
  }

  static async fetchUpdateOffer(): Promise<QuietStartUpdateOffer | null> {
    const info: bundleManager.BundleInfo = await bundleManager.getBundleInfoForSelf(
      bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT
    );
    const bundleName: string = info.name;
    const versionCode: number = info.versionCode;
    const url: string = buildQuietStartCheckUrl(
      ApiConstants.QUIETSTART_APP_ID,
      bundleName,
      versionCode,
      ApiConstants.QUIETSTART_CHANNEL
    );

    const request: http.HttpRequest = http.createHttp();
    try {
      const headers: Record<string, string> = HttpClient.applyUserAgent({
        'Accept': 'application/json'
      });
      // Do not send Bangumi cookies/tokens or route through custom Bangumi proxy.
      const response: http.HttpResponse = await request.request(url, {
        method: http.RequestMethod.GET,
        header: headers,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: CONNECT_TIMEOUT_MS,
        readTimeout: READ_TIMEOUT_MS,
        usingCache: false,
        usingProxy: true
      });
      if (response.responseCode !== 200 || typeof response.result !== 'string') {
        throw new Error(`HTTP ${response.responseCode}`);
      }
      return parseQuietStartUpdateResponse(
        response.result as string,
        ApiConstants.QUIETSTART_APP_ID,
        bundleName,
        versionCode,
        ApiConstants.QUIETSTART_CHANNEL
      );
    } catch (err) {
      throw err instanceof Error ? err : new Error('检查更新失败');
    } finally {
      request.destroy();
    }
  }

  static async confirmUpdate(
    ui: UIContext,
    offer: QuietStartUpdateOffer,
    accentHex: string = ''
  ): Promise<boolean> {
    const message: string = buildQuietStartDialogMessage(offer);
    const confirmColor: ResourceColor = accentHex.length > 0 ? accentHex : $r('sys.color.font_emphasize');
    try {
      const choice = await ui.getPromptAction().showDialog({
        title: '发现新版本',
        message: message,
        alignment: DialogAlignment.Center,
        buttons: [
          { text: '取消', color: $r('sys.color.font_secondary') },
          { text: '去更新', color: confirmColor }
        ]
      });
      return choice.index === 1;
    } catch (e) {
      return false;
    }
  }

  static async openInstaller(
    ui: UIContext,
    offer: QuietStartUpdateOffer,
    active: () => boolean = (): boolean => true
  ): Promise<void> {
    const context: common.UIAbilityContext = ui.getHostContext() as common.UIAbilityContext;
    const want: Want = buildQuietStartInstallerWant(offer);
    try {
      await context.startAbility(want);
    } catch (err) {
      const code: number = (err as BusinessError).code;
      // Fallback to release web page strictly when QuietStart is not installed.
      if (code !== 16000001 && code !== 16000019) {
        throw new Error('未打开轻启');
      }
      if (!active()) {
        return;
      }
      const fallbackUrl: string = buildQuietStartReleasePageUrl(offer);
      try {
        await context.startAbility({
          action: 'ohos.want.action.viewData',
          entities: ['entity.system.browsable'],
          uri: fallbackUrl
        });
      } catch (browserErr) {
        throw new Error('未打开浏览器');
      }
    }
  }

  static async checkOnStartup(ui: UIContext, accentHex: string = ''): Promise<void> {
    if (QuietStartUpdateService.startupChecked || QuietStartUpdateService.startupBusy) {
      return;
    }
    QuietStartUpdateService.startupChecked = true;
    QuietStartUpdateService.startupBusy = true;
    const run: number = QuietStartUpdateService.startupGen + 1;
    QuietStartUpdateService.startupGen = run;
    try {
      const offer: QuietStartUpdateOffer | null = await QuietStartUpdateService.fetchUpdateOffer();
      if (run !== QuietStartUpdateService.startupGen || offer === null) {
        return;
      }
      const confirmed: boolean = await QuietStartUpdateService.confirmUpdate(ui, offer, accentHex);
      if (!confirmed || run !== QuietStartUpdateService.startupGen) {
        return;
      }
      try {
        await QuietStartUpdateService.openInstaller(ui, offer, (): boolean => run === QuietStartUpdateService.startupGen);
      } catch (openErr) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed to open QuietStart updater on startup');
        if (run === QuietStartUpdateService.startupGen) {
          try {
            ui.getPromptAction().showToast({ message: '暂时无法打开更新页面，请稍后重试', duration: 2000 });
          } catch (toastErr) {
            // Ignore toast failure
          }
        }
      }
    } catch (err) {
      // Keep startup check silent on failure so users are never interrupted.
      hilog.debug(LOG_DOMAIN, LOG_TAG, 'Startup update check skipped due to network or validation error');
    } finally {
      if (run === QuietStartUpdateService.startupGen) {
        QuietStartUpdateService.startupBusy = false;
      }
    }
  }

  static async checkManually(ui: UIContext, accentHex: string = ''): Promise<QuietStartCheckOutcome> {
    if (QuietStartUpdateService.manualBusy) {
      return { status: 'busy', message: '正在检查更新…', offer: null };
    }
    QuietStartUpdateService.manualBusy = true;
    const run: number = QuietStartUpdateService.manualGen + 1;
    QuietStartUpdateService.manualGen = run;
    const prompt = ui.getPromptAction();
    try {
      const offer: QuietStartUpdateOffer | null = await QuietStartUpdateService.fetchUpdateOffer();
      if (run !== QuietStartUpdateService.manualGen) {
        return { status: 'cancelled', message: '', offer: null };
      }
      if (offer === null) {
        const msg: string = `当前已是最新版本 (v${HttpClient.getAppVersion()})`;
        prompt.showToast({ message: '当前已是最新版本', duration: 2000 });
        return { status: 'latest', message: msg, offer: null };
      }
      const label: string = offer.version_name.length > 0 ? offer.version_name : `${offer.version_code}`;
      const confirmed: boolean = await QuietStartUpdateService.confirmUpdate(ui, offer, accentHex);
      if (!confirmed || run !== QuietStartUpdateService.manualGen) {
        return { status: 'update', message: `发现新版本 v${label}`, offer: offer };
      }
      try {
        await QuietStartUpdateService.openInstaller(ui, offer, (): boolean => run === QuietStartUpdateService.manualGen);
      } catch (openErr) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed to open QuietStart updater manually');
        if (run === QuietStartUpdateService.manualGen) {
          prompt.showToast({ message: '暂时无法打开更新页面，请稍后重试', duration: 2000 });
        }
      }
      return { status: 'update', message: `发现新版本 v${label}`, offer: offer };
    } catch (err) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'Manual update check failed');
      if (run === QuietStartUpdateService.manualGen) {
        try {
          prompt.showToast({ message: '暂时无法检查更新，请稍后再试', duration: 2000 });
        } catch (toastErr) {
          // Ignore toast failure
        }
      }
      return { status: 'error', message: '暂时无法检查更新，请稍后再试', offer: null };
    } finally {
      if (run === QuietStartUpdateService.manualGen) {
        QuietStartUpdateService.manualBusy = false;
      }
    }
  }
}
