import { http } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import { pasteboard } from '@kit.BasicServicesKit';
import { fileIo } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { AppSettings, AppSettingsRaw, WebDavConfig } from '../model/AppSettings';
import { PreferencesStore, PrefKeys } from './PreferencesStore';
import { HttpClient } from './HttpClient';

export interface BackupPayload {
  version?: number;
  exportedAt?: string;
  settings?: AppSettingsRaw;
  localTracked?: string;
  searchHistory?: string;
}

export class SyncActionResult {
  ok: boolean = false;
  message: string = '';
  data: string = '';

  constructor(ok: boolean, message: string, data: string = '') {
    this.ok = ok;
    this.message = message;
    this.data = data;
  }
}

export class BackupCodec {
  static buildBackupJson(settings: AppSettings, localTrackedJson: string, searchHistoryJson: string): string {
    const payload: BackupPayload = {
      version: 1,
      exportedAt: new Date().toISOString(),
      settings: settings.toRaw(),
      localTracked: localTrackedJson,
      searchHistory: searchHistoryJson
    };
    return JSON.stringify(payload, null, 2);
  }

  static buildSettingsOnlyJson(settings: AppSettings): string {
    const payload: BackupPayload = {
      version: 1,
      exportedAt: new Date().toISOString(),
      settings: settings.toRaw()
    };
    return JSON.stringify(payload, null, 2);
  }

  static parseBackupJson(rawJson: string): BackupPayload | null {
    const trimmed: string = rawJson.trim();
    if (trimmed.length === 0 || !trimmed.startsWith('{')) {
      return null;
    }
    try {
      const parsed: BackupPayload = JSON.parse(trimmed) as BackupPayload;
      if (parsed.settings === undefined && parsed.localTracked === undefined && parsed.searchHistory === undefined) {
        return null;
      }
      return parsed;
    } catch (e) {
      return null;
    }
  }
}

export class WebDavSyncService {
  private static encodeBasicAuth(username: string, password: string): string {
    const encoder: util.TextEncoder = new util.TextEncoder();
    const bytes: Uint8Array = encoder.encodeInto(`${username}:${password}`);
    const base64: util.Base64Helper = new util.Base64Helper();
    const encoded: string = base64.encodeToStringSync(bytes);
    return `Basic ${encoded}`;
  }

  private static resolveProxy(): boolean | http.HttpProxy {
    const enabled: string = PreferencesStore.getString(PrefKeys.PROXY_ENABLED, '0');
    if (enabled !== '1') {
      return true;
    }
    const host: string = PreferencesStore.getString(PrefKeys.PROXY_HOST, '').trim();
    const port: number = Number.parseInt(PreferencesStore.getString(PrefKeys.PROXY_PORT, '').trim(), 10);
    if (host.length > 0 && !Number.isNaN(port) && port > 0 && port <= 65535) {
      const proxyCfg: http.HttpProxy = { host: host, port: port, exclusionList: [] };
      return proxyCfg;
    }
    return true;
  }

  static async copyTextToClipboard(text: string): Promise<boolean> {
    try {
      const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      await pasteboard.getSystemPasteboard().setData(data);
      return true;
    } catch (e) {
      return false;
    }
  }

  static saveSandboxBackupFile(jsonStr: string): string {
    const dir: string = PreferencesStore.getFilesDir();
    if (dir.length === 0) {
      return '';
    }
    const targetPath: string = `${dir}/bangumi_hmos_backup.json`;
    try {
      const file: fileIo.File = fileIo.openSync(
        targetPath,
        fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC
      );
      fileIo.writeSync(file.fd, jsonStr);
      fileIo.closeSync(file);
      return targetPath;
    } catch (e) {
      return '';
    }
  }

  static readSandboxBackupFile(): string {
    const dir: string = PreferencesStore.getFilesDir();
    if (dir.length === 0) {
      return '';
    }
    const targetPath: string = `${dir}/bangumi_hmos_backup.json`;
    try {
      if (!fileIo.accessSync(targetPath)) {
        return '';
      }
      return fileIo.readTextSync(targetPath);
    } catch (e) {
      return '';
    }
  }

  static async testConnection(cfg: WebDavConfig): Promise<SyncActionResult> {
    if (!cfg.isConfigured()) {
      return new SyncActionResult(false, '请填写以 http:// 或 https:// 开头的 WebDAV 目录地址');
    }
    const client: http.HttpRequest = http.createHttp();
    const startMs: number = Date.now();
    try {
      const headers: Record<string, string> = HttpClient.applyUserAgent({});
      if (cfg.username.length > 0) {
        headers['Authorization'] = WebDavSyncService.encodeBasicAuth(cfg.username, cfg.password);
      }
      const res: http.HttpResponse = await client.request(cfg.serverUrl.trim(), {
        method: http.RequestMethod.OPTIONS,
        header: headers,
        connectTimeout: 10000,
        readTimeout: 10000,
        expectDataType: http.HttpDataType.STRING,
        usingProxy: WebDavSyncService.resolveProxy()
      });
      const elapsed: number = Date.now() - startMs;
      if (res.responseCode >= 200 && res.responseCode < 400) {
        return new SyncActionResult(true, `WebDAV 连通成功 (${res.responseCode}, ${elapsed}ms)`);
      }
      if (res.responseCode === 401 || res.responseCode === 403) {
        return new SyncActionResult(false, `WebDAV 鉴权失败 (${res.responseCode})，请检查用户名或应用密码`);
      }
      return new SyncActionResult(false, `WebDAV 服务返回状态码 ${res.responseCode}`);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      return new SyncActionResult(false, `连接 WebDAV 失败：${err.message ?? '网络异常'}`);
    } finally {
      client.destroy();
    }
  }

  static async uploadBackup(cfg: WebDavConfig, jsonStr: string): Promise<SyncActionResult> {
    if (!cfg.isConfigured()) {
      return new SyncActionResult(false, '请先填写完整的 WebDAV 服务器地址');
    }
    const client: http.HttpRequest = http.createHttp();
    try {
      const headers: Record<string, string> = HttpClient.applyUserAgent({
        'Content-Type': 'application/json; charset=utf-8'
      });
      if (cfg.username.length > 0) {
        headers['Authorization'] = WebDavSyncService.encodeBasicAuth(cfg.username, cfg.password);
      }
      const res: http.HttpResponse = await client.request(cfg.targetFileUrl(), {
        method: http.RequestMethod.PUT,
        header: headers,
        extraData: jsonStr,
        connectTimeout: HttpClient.getConnectTimeoutMs(),
        readTimeout: HttpClient.getReadTimeoutMs(),
        expectDataType: http.HttpDataType.STRING,
        usingProxy: WebDavSyncService.resolveProxy()
      });
      if (res.responseCode >= 200 && res.responseCode < 300) {
        return new SyncActionResult(true, `已同步备份至 WebDAV (${cfg.fileName})`);
      }
      return new SyncActionResult(false, `WebDAV 上传失败 (HTTP ${res.responseCode})`);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      return new SyncActionResult(false, `WebDAV 上传异常：${err.message ?? '网络错误'}`);
    } finally {
      client.destroy();
    }
  }

  static async downloadBackup(cfg: WebDavConfig): Promise<SyncActionResult> {
    if (!cfg.isConfigured()) {
      return new SyncActionResult(false, '请先填写完整的 WebDAV 服务器地址');
    }
    const client: http.HttpRequest = http.createHttp();
    try {
      const headers: Record<string, string> = HttpClient.applyUserAgent({
        'Accept': 'application/json'
      });
      if (cfg.username.length > 0) {
        headers['Authorization'] = WebDavSyncService.encodeBasicAuth(cfg.username, cfg.password);
      }
      const res: http.HttpResponse = await client.request(cfg.targetFileUrl(), {
        method: http.RequestMethod.GET,
        header: headers,
        connectTimeout: HttpClient.getConnectTimeoutMs(),
        readTimeout: HttpClient.getReadTimeoutMs(),
        expectDataType: http.HttpDataType.STRING,
        usingProxy: WebDavSyncService.resolveProxy()
      });
      if (res.responseCode >= 200 && res.responseCode < 300 && typeof res.result === 'string') {
        return new SyncActionResult(true, '已从 WebDAV 拉取备份', res.result as string);
      }
      if (res.responseCode === 404) {
        return new SyncActionResult(false, `远端未找到备份文件 (${cfg.fileName})`);
      }
      return new SyncActionResult(false, `WebDAV 拉取失败 (HTTP ${res.responseCode})`);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      return new SyncActionResult(false, `WebDAV 拉取异常：${err.message ?? '网络错误'}`);
    } finally {
      client.destroy();
    }
  }
}