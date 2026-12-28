import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ApiConstants } from '../common/Constants';
import { PreferencesStore, PrefKeys } from './PreferencesStore';

const LOG_DOMAIN: number = 0x0B60;
const LOG_TAG: string = 'BgmHttpClient';

export class HttpResult {
  ok: boolean = false;
  statusCode: number = 0;
  body: string = '';
  errorMessage: string = '';

  constructor(ok: boolean, statusCode: number, body: string, errorMessage: string = '') {
    this.ok = ok;
    this.statusCode = statusCode;
    this.body = body;
    this.errorMessage = errorMessage;
  }
}

export class PingResult {
  label: string = '';
  url: string = '';
  ok: boolean = false;
  statusCode: number = 0;
  latencyMs: number = 0;
  message: string = '';

  constructor(label: string, url: string, ok: boolean, statusCode: number, latencyMs: number, message: string) {
    this.label = label;
    this.url = url;
    this.ok = ok;
    this.statusCode = statusCode;
    this.latencyMs = latencyMs;
    this.message = message;
  }
}

export class HttpClient {
  private static responseCacheCount: number = 0;
  private static connectTimeoutMs: number = ApiConstants.CONNECT_TIMEOUT_MS;
  private static readTimeoutMs: number = ApiConstants.READ_TIMEOUT_MS;
  private static appVersion: string = ApiConstants.APP_VERSION;
  private static globalUserAgent: string = ApiConstants.buildUserAgent(ApiConstants.APP_VERSION);

  static setTimeouts(connectSec: number, readSec: number): void {
    const cSec: number = Math.max(5, Math.min(60, Math.round(connectSec)));
    const rSec: number = Math.max(5, Math.min(90, Math.round(readSec)));
    HttpClient.connectTimeoutMs = cSec * 1000;
    HttpClient.readTimeoutMs = rSec * 1000;
  }

  static getConnectTimeoutMs(): number {
    return HttpClient.connectTimeoutMs;
  }

  static getReadTimeoutMs(): number {
    return HttpClient.readTimeoutMs;
  }

  static getAppVersion(): string {
    return HttpClient.appVersion;
  }

  static getUserAgent(): string {
    return HttpClient.globalUserAgent;
  }

  static setUserAgentVersion(version: string): void {
    const trimmed: string = version.trim();
    HttpClient.appVersion = trimmed.length > 0 ? trimmed : ApiConstants.APP_VERSION;
    HttpClient.globalUserAgent = ApiConstants.buildUserAgent(HttpClient.appVersion);
  }

  static applyUserAgent(headers: Record<string, string>): Record<string, string> {
    headers['User-Agent'] = HttpClient.getUserAgent();
    return headers;
  }

  static getApiCacheCount(): number {
    return HttpClient.responseCacheCount;
  }

  static resetApiCacheCount(): void {
    HttpClient.responseCacheCount = 0;
  }

  private static buildJsonHeaders(token: string, hasBody: boolean): Record<string, string> {
    const headers: Record<string, string> = HttpClient.applyUserAgent({
      'Accept': 'application/json'
    });
    if (hasBody) {
      headers['Content-Type'] = 'application/json';
    }
    if (token.length > 0) {
      headers['Authorization'] = `Bearer ${token}`;
    }
    return headers;
  }

  private static async executeRequest(
    url: string,
    method: http.RequestMethod,
    headers: Object,
    extraData?: string
  ): Promise<HttpResult> {
    const client: http.HttpRequest = http.createHttp();
    try {
      const options: http.HttpRequestOptions = {
        method: method,
        header: headers,
        connectTimeout: HttpClient.connectTimeoutMs,
        readTimeout: HttpClient.readTimeoutMs,
        expectDataType: http.HttpDataType.STRING,
        usingProxy: HttpClient.resolveProxyOption()
      };
      if (extraData !== undefined) {
        options.extraData = extraData;
      }
      const response: http.HttpResponse = await client.request(url, options);
      const code: number = response.responseCode;
      const bodyText: string = typeof response.result === 'string' ? response.result : '';
      if (code >= 200 && code < 300) {
        HttpClient.responseCacheCount = HttpClient.responseCacheCount + 1;
        return new HttpResult(true, code, bodyText, '');
      }
      const errMsg: string = HttpClient.extractErrorMessage(code, bodyText);
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'HTTP %{public}d for %{public}s: %{public}s', code, url, errMsg);
      return new HttpResult(false, code, bodyText, errMsg);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      const rawMsg: string = err.message !== undefined && err.message.length > 0
        ? err.message
        : `网络请求失败 (${err.code ?? -1})`;
      hilog.error(LOG_DOMAIN, LOG_TAG, 'HTTP exception for %{public}s: %{public}s', url, rawMsg);
      return new HttpResult(false, 0, '', HttpClient.friendlyNetworkError(rawMsg));
    } finally {
      client.destroy();
    }
  }

  static resolveProxyOption(): boolean | http.HttpProxy {
    const enabled: string = PreferencesStore.getString(PrefKeys.PROXY_ENABLED, '0');
    if (enabled !== '1') {
      return true;
    }
    const host: string = PreferencesStore.getString(PrefKeys.PROXY_HOST, '').trim();
    const portStr: string = PreferencesStore.getString(PrefKeys.PROXY_PORT, '').trim();
    const port: number = Number.parseInt(portStr, 10);
    if (host.length > 0 && !Number.isNaN(port) && port > 0 && port <= 65535) {
      const proxyCfg: http.HttpProxy = {
        host: host,
        port: port,
        exclusionList: []
      };
      return proxyCfg;
    }
    return true;
  }

  private static friendlyNetworkError(rawMsg: string): string {
    const lower: string = rawMsg.toLowerCase();
    if (lower.includes('timeout') || lower.includes('timed out')) {
      return '连接 Bangumi 超时，请检查网络或代理设置';
    }
    if (lower.includes('resolve host') || lower.includes('dns')) {
      return '无法解析 Bangumi 域名，请检查网络连接';
    }
    if (lower.includes('connect') || lower.includes('refused')) {
      return '无法连接到 Bangumi 服务器或代理端口';
    }
    if (lower.includes('internal error')) {
      return '网络连接波动，请点击重新加载';
    }
    return rawMsg;
  }

  private static extractErrorMessage(code: number, bodyText: string): string {
    if (code === 401) {
      return 'Access Token 无效或已过期，请重新绑定';
    }
    if (code === 404) {
      return '请求的条目或数据不存在';
    }
    if (code === 429) {
      return '请求过于频繁，请稍后重试';
    }
    if (bodyText.length > 0 && bodyText.startsWith('{')) {
      try {
        const parsed: ApiErrorBody = JSON.parse(bodyText) as ApiErrorBody;
        if (parsed.description !== undefined && parsed.description.length > 0) {
          return parsed.description;
        }
        if (parsed.title !== undefined && parsed.title.length > 0) {
          return parsed.title;
        }
      } catch (e) {
        hilog.debug(LOG_DOMAIN, LOG_TAG, 'Error body parse skipped');
      }
    }
    return `服务返回错误 (${code})`;
  }

  static async getJson(url: string, token: string = ''): Promise<HttpResult> {
    const headers: Record<string, string> = HttpClient.buildJsonHeaders(token, false);
    return HttpClient.executeRequest(url, http.RequestMethod.GET, headers);
  }

  static async postJson(url: string, bodyJson: string, token: string = ''): Promise<HttpResult> {
    const headers: Record<string, string> = HttpClient.buildJsonHeaders(token, true);
    return HttpClient.executeRequest(url, http.RequestMethod.POST, headers, bodyJson);
  }

  static async putJson(url: string, bodyJson: string, token: string = ''): Promise<HttpResult> {
    const headers: Record<string, string> = HttpClient.buildJsonHeaders(token, true);
    return HttpClient.executeRequest(url, http.RequestMethod.PUT, headers, bodyJson);
  }

  static async patchJson(url: string, bodyJson: string, token: string = ''): Promise<HttpResult> {
    const headers: Record<string, string> = HttpClient.buildJsonHeaders(token, true);
    const patchMethod: http.RequestMethod = 'PATCH' as http.RequestMethod;
    return HttpClient.executeRequest(url, patchMethod, headers, bodyJson);
  }

  static isCustomProxyActive(): boolean {
    const enabled: string = PreferencesStore.getString(PrefKeys.PROXY_ENABLED, '0');
    if (enabled !== '1') {
      return false;
    }
    const host: string = PreferencesStore.getString(PrefKeys.PROXY_HOST, '').trim();
    const port: number = Number.parseInt(PreferencesStore.getString(PrefKeys.PROXY_PORT, '').trim(), 10);
    return host.length > 0 && !Number.isNaN(port) && port > 0 && port <= 65535;
  }

  static async getBinary(url: string): Promise<ArrayBuffer | null> {
    const client: http.HttpRequest = http.createHttp();
    try {
      const headers: Record<string, string> = HttpClient.applyUserAgent({
        'Accept': 'image/*,*/*;q=0.8'
      });
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.GET,
        header: headers,
        connectTimeout: HttpClient.connectTimeoutMs,
        readTimeout: HttpClient.readTimeoutMs,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        usingProxy: HttpClient.resolveProxyOption()
      };
      const response: http.HttpResponse = await client.request(url, options);
      if (response.responseCode >= 200 && response.responseCode < 300 && response.result instanceof ArrayBuffer) {
        return response.result as ArrayBuffer;
      }
      return null;
    } catch (error) {
      return null;
    } finally {
      client.destroy();
    }
  }

  private static isBangumiWebUrl(url: string): boolean {
    const lower: string = url.toLowerCase();
    return lower.startsWith('https://bgm.tv/') ||
      lower.startsWith('https://bangumi.tv/') ||
      lower.startsWith('https://chii.in/') ||
      lower === 'https://bgm.tv' ||
      lower === 'https://bangumi.tv' ||
      lower === 'https://chii.in';
  }

  static async getHtml(url: string, cookie: string = ''): Promise<HttpResult> {
    const headers: Record<string, string> = HttpClient.applyUserAgent({
      'Accept': 'text/html,application/xhtml+xml;q=0.9,*/*;q=0.8',
      'Accept-Language': 'zh-CN,zh;q=0.9'
    });
    const trimmedCookie: string = cookie.trim();
    if (trimmedCookie.length > 0 && HttpClient.isBangumiWebUrl(url)) {
      headers['Cookie'] = trimmedCookie;
    }
    return HttpClient.executeRequest(url, http.RequestMethod.GET, headers);
  }

  static async pingUrl(label: string, url: string): Promise<PingResult> {
    const client: http.HttpRequest = http.createHttp();
    const startMs: number = Date.now();
    try {
      const headers: Record<string, string> = HttpClient.applyUserAgent({});
      const res: http.HttpResponse = await client.request(url, {
        method: http.RequestMethod.HEAD,
        header: headers,
        connectTimeout: 8000,
        readTimeout: 8000,
        expectDataType: http.HttpDataType.STRING,
        usingProxy: HttpClient.resolveProxyOption()
      });
      const elapsed: number = Date.now() - startMs;
      const ok: boolean = res.responseCode >= 200 && res.responseCode < 400;
      return new PingResult(
        label,
        url,
        ok,
        res.responseCode,
        elapsed,
        ok ? `连通正常 · ${elapsed} ms` : `HTTP ${res.responseCode} · ${elapsed} ms`
      );
    } catch (error) {
      const elapsed: number = Date.now() - startMs;
      const err: BusinessError = error as BusinessError;
      return new PingResult(label, url, false, 0, elapsed, HttpClient.friendlyNetworkError(err.message ?? '连接失败'));
    } finally {
      client.destroy();
    }
  }
}

interface ApiErrorBody {
  title?: string;
  description?: string;
}