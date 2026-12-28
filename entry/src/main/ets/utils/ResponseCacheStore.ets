import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';

const LOG_DOMAIN: number = 0x0B60;
const LOG_TAG: string = 'BgmRespCache';
const CACHE_DIR_NAME: string = 'bgm_response_cache';

/**
 * Persistent sandbox file cache for API/HTML payloads so cold starts render immediately
 * from the last successful fetch (stale-while-revalidate) even when offline.
 */
export class ResponseCacheStore {
  private static cacheDirPath: string = '';
  private static memoryCache: Map<string, string> = new Map<string, string>();
  private static encoder: util.TextEncoder = new util.TextEncoder();
  private static decoder: util.TextDecoder = util.TextDecoder.create('utf-8');

  static init(filesDir: string): void {
    if (filesDir.length === 0) {
      return;
    }
    const dir: string = `${filesDir}/${CACHE_DIR_NAME}`;
    ResponseCacheStore.cacheDirPath = dir;
    try {
      if (!fs.accessSync(dir)) {
        fs.mkdirSync(dir, true);
      }
    } catch (e) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed to ensure cache dir');
    }
  }

  static sanitizeKey(rawKey: string): string {
    const cleaned: string = rawKey.replace(/[^a-zA-Z0-9._-]/g, '_');
    return cleaned.length > 96 ? cleaned.substring(0, 96) : cleaned;
  }

  private static filePathFor(key: string): string {
    if (ResponseCacheStore.cacheDirPath.length === 0) {
      return '';
    }
    return `${ResponseCacheStore.cacheDirPath}/${ResponseCacheStore.sanitizeKey(key)}.json`;
  }

  static getText(key: string): string {
    const safeKey: string = ResponseCacheStore.sanitizeKey(key);
    const inMem: string | undefined = ResponseCacheStore.memoryCache.get(safeKey);
    if (inMem !== undefined) {
      return inMem;
    }
    const path: string = ResponseCacheStore.filePathFor(safeKey);
    if (path.length === 0) {
      return '';
    }
    try {
      if (!fs.accessSync(path)) {
        return '';
      }
      const stat: fs.Stat = fs.statSync(path);
      if (stat.size <= 0 || stat.size > 4 * 1024 * 1024) {
        return '';
      }
      const file: fs.File = fs.openSync(path, fs.OpenMode.READ_ONLY);
      try {
        const buf: ArrayBuffer = new ArrayBuffer(stat.size);
        fs.readSync(file.fd, buf);
        const text: string = ResponseCacheStore.decoder.decodeToString(new Uint8Array(buf));
        ResponseCacheStore.memoryCache.set(safeKey, text);
        return text;
      } finally {
        fs.closeSync(file);
      }
    } catch (e) {
      return '';
    }
  }

  static setText(key: string, payload: string): void {
    if (payload.length === 0 || payload.length > 2 * 1024 * 1024) {
      return;
    }
    const safeKey: string = ResponseCacheStore.sanitizeKey(key);
    ResponseCacheStore.memoryCache.set(safeKey, payload);
    const path: string = ResponseCacheStore.filePathFor(safeKey);
    if (path.length === 0) {
      return;
    }
    try {
      if (!fs.accessSync(ResponseCacheStore.cacheDirPath)) {
        fs.mkdirSync(ResponseCacheStore.cacheDirPath, true);
      }
      const file: fs.File = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.WRITE_ONLY);
      try {
        const encoded: Uint8Array = ResponseCacheStore.encoder.encodeInto(payload);
        fs.writeSync(file.fd, encoded.buffer);
      } finally {
        fs.closeSync(file);
      }
    } catch (e) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed to write cache entry %{public}s', safeKey);
    }
  }

  static clearAll(): void {
    ResponseCacheStore.memoryCache.clear();
    if (ResponseCacheStore.cacheDirPath.length === 0) {
      return;
    }
    try {
      if (!fs.accessSync(ResponseCacheStore.cacheDirPath)) {
        return;
      }
      const entries: string[] = fs.listFileSync(ResponseCacheStore.cacheDirPath);
      for (let i: number = 0; i < entries.length; i++) {
        try {
          fs.unlinkSync(`${ResponseCacheStore.cacheDirPath}/${entries[i]}`);
        } catch (e) {
          // Ignore single file cleanup error
        }
      }
    } catch (e) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed to clear cache dir');
    }
  }

  static getEntryCount(): number {
    if (ResponseCacheStore.cacheDirPath.length === 0) {
      return ResponseCacheStore.memoryCache.size;
    }
    try {
      if (!fs.accessSync(ResponseCacheStore.cacheDirPath)) {
        return 0;
      }
      return fs.listFileSync(ResponseCacheStore.cacheDirPath).length;
    } catch (e) {
      return ResponseCacheStore.memoryCache.size;
    }
  }

  static getTotalSizeKb(): number {
    if (ResponseCacheStore.cacheDirPath.length === 0) {
      return 0;
    }
    try {
      if (!fs.accessSync(ResponseCacheStore.cacheDirPath)) {
        return 0;
      }
      const entries: string[] = fs.listFileSync(ResponseCacheStore.cacheDirPath);
      let totalBytes: number = 0;
      for (let i: number = 0; i < entries.length; i++) {
        try {
          const stat: fs.Stat = fs.statSync(`${ResponseCacheStore.cacheDirPath}/${entries[i]}`);
          if (stat.size > 0) {
            totalBytes += stat.size;
          }
        } catch (e) {
          // Ignore single file stat failure
        }
      }
      return Math.round(totalBytes / 1024);
    } catch (e) {
      return 0;
    }
  }

  static getEntryAgeMinutes(key: string): number {
    const path: string = ResponseCacheStore.filePathFor(ResponseCacheStore.sanitizeKey(key));
    if (path.length === 0) {
      return Number.MAX_SAFE_INTEGER;
    }
    try {
      if (!fs.accessSync(path)) {
        return Number.MAX_SAFE_INTEGER;
      }
      const stat: fs.Stat = fs.statSync(path);
      const rawMtime: number = stat.mtime;
      if (rawMtime <= 0) {
        return Number.MAX_SAFE_INTEGER;
      }
      const mtimeMs: number = rawMtime > 1000000000000 ? rawMtime : rawMtime * 1000;
      const ageMs: number = Date.now() - mtimeMs;
      return ageMs > 0 ? ageMs / 60000 : 0;
    } catch (e) {
      return Number.MAX_SAFE_INTEGER;
    }
  }

  static isFresh(key: string, maxAgeMinutes: number): boolean {
    if (maxAgeMinutes <= 0) {
      return false;
    }
    return ResponseCacheStore.getEntryAgeMinutes(key) <= maxAgeMinutes;
  }
}
