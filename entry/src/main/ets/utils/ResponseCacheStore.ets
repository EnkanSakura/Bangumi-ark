import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { CacheMetaRecord, CacheMetaStats, LocalDatabase } from './LocalDatabase';

const LOG_DOMAIN: number = 0x0B60;
const LOG_TAG: string = 'BgmRespCache';
const CACHE_DIR_NAME: string = 'bgm_response_cache';

const MAX_KEY_LENGTH: number = 96;
const HASH_SUFFIX_LENGTH: number = 8;
const MAX_WRITE_PAYLOAD_CHARS: number = 2 * 1024 * 1024;
const MAX_READ_FILE_BYTES: number = 4 * 1024 * 1024;
const LARGE_PAYLOAD_THRESHOLD_CHARS: number = 20 * 1024;
const SMALL_FLUSH_DELAY_MS: number = 50;
const LARGE_FLUSH_DELAY_MS: number = 1500;
const ACCESS_TOUCH_THROTTLE_MS: number = 60 * 1000;
const STARTUP_EVICT_DELAY_MS: number = 3000;

export const RESP_CACHE_MAX_MEMORY_ENTRIES: number = 120;
export const RESP_CACHE_MAX_MEMORY_CHARS: number = 4 * 1024 * 1024;
export const RESP_CACHE_MAX_DISK_ENTRIES: number = 400;
export const RESP_CACHE_MAX_DISK_BYTES: number = 50 * 1024 * 1024;
export const RESP_CACHE_MAX_AGE_MS: number = 14 * 24 * 60 * 60 * 1000;

/**
 * Fully async sandbox response cache (A1 hash key, B1 cacheDir, C3 RelationalStore meta + LRU/age eviction,
 * D2 async read/write with coalesced atomic tmp+rename persistence).
 */
export class ResponseCacheStore {
  private static cacheDirPath: string = '';
  private static legacyFilesDirPath: string = '';
  private static initPromise: Promise<void> | null = null;
  private static dirReady: boolean = false;

  private static memoryCache: Map<string, string> = new Map<string, string>();
  private static memoryTotalChars: number = 0;
  private static pendingWrites: Map<string, string> = new Map<string, string>();
  private static updatedAtCache: Map<string, number> = new Map<string, number>();
  private static lastTouchSentAt: Map<string, number> = new Map<string, number>();

  private static writeQueue: Promise<void> = Promise.resolve();
  private static clearEpoch: number = 0;
  private static smallFlushTimer: number = -1;
  private static largeFlushTimer: number = -1;
  private static evictTimer: number = -1;
  private static evictionRunning: boolean = false;

  private static encoder: util.TextEncoder = new util.TextEncoder();
  private static decoder: util.TextDecoder = util.TextDecoder.create('utf-8');

  static setDirectories(cacheDir: string, legacyFilesDir: string = ''): void {
    if (cacheDir.length > 0) {
      ResponseCacheStore.cacheDirPath = `${cacheDir}/${CACHE_DIR_NAME}`;
    }
    if (legacyFilesDir.length > 0) {
      ResponseCacheStore.legacyFilesDirPath = `${legacyFilesDir}/${CACHE_DIR_NAME}`;
    }
  }

  static init(cacheDir: string, legacyFilesDir: string = ''): Promise<void> {
    ResponseCacheStore.setDirectories(cacheDir, legacyFilesDir);
    if (ResponseCacheStore.initPromise !== null) {
      return ResponseCacheStore.initPromise;
    }
    ResponseCacheStore.initPromise = ResponseCacheStore.prepareDirectoriesAsync();
    return ResponseCacheStore.initPromise;
  }

  private static async prepareDirectoriesAsync(): Promise<void> {
    if (ResponseCacheStore.cacheDirPath.length > 0) {
      try {
        const exists: boolean = await fs.access(ResponseCacheStore.cacheDirPath);
        if (!exists) {
          await fs.mkdir(ResponseCacheStore.cacheDirPath, true);
        }
        ResponseCacheStore.dirReady = true;
      } catch (e) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed to ensure cacheDir response cache');
      }
    }
    // B1: one-time cleanup of legacy filesDir/bgm_response_cache
    if (
      ResponseCacheStore.legacyFilesDirPath.length > 0 &&
      ResponseCacheStore.legacyFilesDirPath !== ResponseCacheStore.cacheDirPath
    ) {
      await ResponseCacheStore.removeDirectoryContentsSafe(ResponseCacheStore.legacyFilesDirPath, true);
    }
    ResponseCacheStore.scheduleDeferredEviction(STARTUP_EVICT_DELAY_MS);
  }

  private static async ensureReady(): Promise<boolean> {
    if (ResponseCacheStore.dirReady && ResponseCacheStore.cacheDirPath.length > 0) {
      return true;
    }
    if (ResponseCacheStore.initPromise !== null) {
      const pendingInit: Promise<void> = ResponseCacheStore.initPromise;
      await pendingInit;
      return ResponseCacheStore.dirReady;
    }
    if (ResponseCacheStore.cacheDirPath.length === 0) {
      return false;
    }
    try {
      const exists: boolean = await fs.access(ResponseCacheStore.cacheDirPath);
      if (!exists) {
        await fs.mkdir(ResponseCacheStore.cacheDirPath, true);
      }
      ResponseCacheStore.dirReady = true;
      return true;
    } catch (e) {
      return false;
    }
  }

  /**
   * Deterministic 32-bit FNV-1a hash formatted as 8 lowercase hex characters.
   */
  static hashHex8(input: string): string {
    let hash: number = 0x811c9dc5;
    for (let i: number = 0; i < input.length; i++) {
      hash ^= input.charCodeAt(i);
      hash = Math.imul(hash, 0x01000193);
    }
    const unsigned: number = hash >>> 0;
    return unsigned.toString(16).padStart(HASH_SUFFIX_LENGTH, '0');
  }

  /**
   * A1: Keep readable prefix; whenever characters are replaced or length exceeds 96,
   * append `_<8-char-fnv1a>` so truncated or normalized keys never collide.
   */
  static sanitizeKey(rawKey: string): string {
    const cleaned: string = rawKey.replace(/[^a-zA-Z0-9._-]/g, '_');
    const needsHash: boolean = cleaned !== rawKey || cleaned.length > MAX_KEY_LENGTH;
    if (!needsHash) {
      return cleaned;
    }
    const maxPrefixLen: number = MAX_KEY_LENGTH - 1 - HASH_SUFFIX_LENGTH;
    const prefix: string = cleaned.length > maxPrefixLen ? cleaned.substring(0, maxPrefixLen) : cleaned;
    return `${prefix}_${ResponseCacheStore.hashHex8(rawKey)}`;
  }

  static fileNameForSafeKey(safeKey: string): string {
    return `${safeKey}.json`;
  }

  private static filePathForSafeKey(safeKey: string): string {
    if (ResponseCacheStore.cacheDirPath.length === 0) {
      return '';
    }
    return `${ResponseCacheStore.cacheDirPath}/${ResponseCacheStore.fileNameForSafeKey(safeKey)}`;
  }

  // ==================== Bounded Memory LRU ====================

  static getMemoryEntryCount(): number {
    return ResponseCacheStore.memoryCache.size;
  }

  static getMemoryTotalChars(): number {
    return ResponseCacheStore.memoryTotalChars;
  }

  static clearMemoryCache(): void {
    ResponseCacheStore.memoryCache.clear();
    ResponseCacheStore.memoryTotalChars = 0;
  }

  private static putMemory(safeKey: string, payload: string): void {
    if (payload.length > RESP_CACHE_MAX_MEMORY_CHARS) {
      return;
    }
    const existing: string | undefined = ResponseCacheStore.memoryCache.get(safeKey);
    if (existing !== undefined) {
      ResponseCacheStore.memoryTotalChars -= existing.length;
      ResponseCacheStore.memoryCache.delete(safeKey);
    }
    ResponseCacheStore.memoryCache.set(safeKey, payload);
    ResponseCacheStore.memoryTotalChars += payload.length;
    ResponseCacheStore.trimMemoryCache();
  }

  private static getMemory(safeKey: string): string | undefined {
    const hit: string | undefined = ResponseCacheStore.memoryCache.get(safeKey);
    if (hit !== undefined) {
      ResponseCacheStore.memoryCache.delete(safeKey);
      ResponseCacheStore.memoryCache.set(safeKey, hit);
    }
    return hit;
  }

  private static trimMemoryCache(): void {
    while (
      ResponseCacheStore.memoryCache.size > RESP_CACHE_MAX_MEMORY_ENTRIES ||
      ResponseCacheStore.memoryTotalChars > RESP_CACHE_MAX_MEMORY_CHARS
    ) {
      const oldest: IteratorResult<string> = ResponseCacheStore.memoryCache.keys().next();
      if (oldest.done || oldest.value === undefined) {
        break;
      }
      const oldVal: string | undefined = ResponseCacheStore.memoryCache.get(oldest.value);
      ResponseCacheStore.memoryCache.delete(oldest.value);
      if (oldVal !== undefined) {
        ResponseCacheStore.memoryTotalChars -= oldVal.length;
      }
    }
    if (ResponseCacheStore.memoryTotalChars < 0) {
      ResponseCacheStore.memoryTotalChars = 0;
    }
  }

  private static removeMemory(safeKey: string): void {
    const existing: string | undefined = ResponseCacheStore.memoryCache.get(safeKey);
    if (existing !== undefined) {
      ResponseCacheStore.memoryTotalChars -= existing.length;
      ResponseCacheStore.memoryCache.delete(safeKey);
    }
  }

  // ==================== Async Read / Write ====================

  static async getTextAsync(key: string): Promise<string> {
    if (key.length === 0) {
      return '';
    }
    const safeKey: string = ResponseCacheStore.sanitizeKey(key);
    const inMem: string | undefined = ResponseCacheStore.getMemory(safeKey);
    if (inMem !== undefined) {
      ResponseCacheStore.touchAccessThrottled(safeKey);
      return inMem;
    }
    const pending: string | undefined = ResponseCacheStore.pendingWrites.get(safeKey);
    if (pending !== undefined) {
      ResponseCacheStore.putMemory(safeKey, pending);
      ResponseCacheStore.touchAccessThrottled(safeKey);
      return pending;
    }
    const ready: boolean = await ResponseCacheStore.ensureReady();
    if (!ready) {
      return '';
    }
    const path: string = ResponseCacheStore.filePathForSafeKey(safeKey);
    if (path.length === 0) {
      return '';
    }
    const readEpoch: number = ResponseCacheStore.clearEpoch;
    try {
      const exists: boolean = await fs.access(path);
      if (!exists) {
        return '';
      }
      const stat: fs.Stat = await fs.stat(path);
      if (stat.size <= 0 || stat.size > MAX_READ_FILE_BYTES) {
        return '';
      }
      const file: fs.File = await fs.open(path, fs.OpenMode.READ_ONLY);
      try {
        const buf: ArrayBuffer = new ArrayBuffer(stat.size);
        const readBytes: number = await fs.read(file.fd, buf);
        if (readBytes <= 0) {
          return '';
        }
        const view: Uint8Array = new Uint8Array(buf, 0, readBytes);
        const text: string = ResponseCacheStore.decoder.decodeToString(view);
        if (readEpoch === ResponseCacheStore.clearEpoch) {
          ResponseCacheStore.putMemory(safeKey, text);
          ResponseCacheStore.touchAccessThrottled(safeKey);
        }
        return text;
      } finally {
        await fs.close(file);
      }
    } catch (e) {
      return '';
    }
  }

  static setText(key: string, payload: string): void {
    if (key.length === 0 || payload.length === 0 || payload.length > MAX_WRITE_PAYLOAD_CHARS) {
      return;
    }
    const safeKey: string = ResponseCacheStore.sanitizeKey(key);
    ResponseCacheStore.putMemory(safeKey, payload);
    ResponseCacheStore.updatedAtCache.set(safeKey, Date.now());
    ResponseCacheStore.pendingWrites.set(safeKey, payload);
    if (payload.length >= LARGE_PAYLOAD_THRESHOLD_CHARS) {
      ResponseCacheStore.scheduleLargeFlush();
    } else {
      ResponseCacheStore.scheduleSmallFlush();
    }
  }

  private static scheduleSmallFlush(): void {
    if (ResponseCacheStore.smallFlushTimer >= 0) {
      return;
    }
    ResponseCacheStore.smallFlushTimer = setTimeout(() => {
      ResponseCacheStore.smallFlushTimer = -1;
      ResponseCacheStore.flush().catch(() => {
        // Errors are logged inside flush
      });
    }, SMALL_FLUSH_DELAY_MS);
  }

  private static scheduleLargeFlush(): void {
    if (ResponseCacheStore.largeFlushTimer >= 0) {
      return;
    }
    ResponseCacheStore.largeFlushTimer = setTimeout(() => {
      ResponseCacheStore.largeFlushTimer = -1;
      ResponseCacheStore.flush().catch(() => {
        // Errors are logged inside flush
      });
    }, LARGE_FLUSH_DELAY_MS);
  }

  private static clearTimers(): void {
    if (ResponseCacheStore.smallFlushTimer >= 0) {
      clearTimeout(ResponseCacheStore.smallFlushTimer);
      ResponseCacheStore.smallFlushTimer = -1;
    }
    if (ResponseCacheStore.largeFlushTimer >= 0) {
      clearTimeout(ResponseCacheStore.largeFlushTimer);
      ResponseCacheStore.largeFlushTimer = -1;
    }
    if (ResponseCacheStore.evictTimer >= 0) {
      clearTimeout(ResponseCacheStore.evictTimer);
      ResponseCacheStore.evictTimer = -1;
    }
  }

  static flush(): Promise<void> {
    if (ResponseCacheStore.smallFlushTimer >= 0) {
      clearTimeout(ResponseCacheStore.smallFlushTimer);
      ResponseCacheStore.smallFlushTimer = -1;
    }
    if (ResponseCacheStore.largeFlushTimer >= 0) {
      clearTimeout(ResponseCacheStore.largeFlushTimer);
      ResponseCacheStore.largeFlushTimer = -1;
    }
    if (ResponseCacheStore.pendingWrites.size === 0) {
      return ResponseCacheStore.writeQueue;
    }
    const batch: Array<[string, string]> = [];
    ResponseCacheStore.pendingWrites.forEach((value: string, key: string) => {
      batch.push([key, value]);
    });
    ResponseCacheStore.pendingWrites.clear();
    const batchEpoch: number = ResponseCacheStore.clearEpoch;

    const next: Promise<void> = ResponseCacheStore.writeQueue.then(async () => {
      const ready: boolean = await ResponseCacheStore.ensureReady();
      if (!ready) {
        return;
      }
      for (let i: number = 0; i < batch.length; i++) {
        if (batchEpoch !== ResponseCacheStore.clearEpoch) {
          return;
        }
        const safeKey: string = batch[i][0];
        const payload: string = batch[i][1];
        await ResponseCacheStore.writeSingleAtomic(safeKey, payload, batchEpoch);
      }
    });
    ResponseCacheStore.writeQueue = next;
    return next;
  }

  private static async writeSingleAtomic(safeKey: string, payload: string, batchEpoch: number): Promise<void> {
    const path: string = ResponseCacheStore.filePathForSafeKey(safeKey);
    if (path.length === 0) {
      return;
    }
    const tmpPath: string = `${path}.${batchEpoch}.tmp`;
    let byteLength: number = 0;
    try {
      const existsDir: boolean = await fs.access(ResponseCacheStore.cacheDirPath);
      if (!existsDir) {
        await fs.mkdir(ResponseCacheStore.cacheDirPath, true);
      }
      const encoded: Uint8Array = ResponseCacheStore.encoder.encodeInto(payload);
      byteLength = encoded.byteLength;
      const slice: ArrayBuffer = encoded.buffer.slice(encoded.byteOffset, encoded.byteOffset + encoded.byteLength);
      const file: fs.File = await fs.open(tmpPath, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.WRITE_ONLY);
      try {
        await fs.write(file.fd, slice);
      } finally {
        await fs.close(file);
      }
      if (batchEpoch !== ResponseCacheStore.clearEpoch) {
        try {
          await fs.unlink(tmpPath);
        } catch (e) {
          // Ignore cleanup error
        }
        return;
      }
      await fs.rename(tmpPath, path);
      if (batchEpoch !== ResponseCacheStore.clearEpoch) {
        try {
          await fs.unlink(path);
        } catch (e) {
          // Ignore cleanup error
        }
        return;
      }
      const nowMs: number = ResponseCacheStore.updatedAtCache.get(safeKey) ?? Date.now();
      await LocalDatabase.upsertCacheMeta(new CacheMetaRecord(
        safeKey,
        ResponseCacheStore.fileNameForSafeKey(safeKey),
        byteLength,
        nowMs,
        nowMs
      ));
    } catch (e) {
      try {
        const tmpExists: boolean = await fs.access(tmpPath);
        if (tmpExists) {
          await fs.unlink(tmpPath);
        }
      } catch (cleanupErr) {
        // Ignore temp cleanup failure
      }
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed atomic write for cache entry %{public}s', safeKey);
    }
  }

  private static touchAccessThrottled(safeKey: string): void {
    const nowMs: number = Date.now();
    const last: number | undefined = ResponseCacheStore.lastTouchSentAt.get(safeKey);
    if (last !== undefined && nowMs - last < ACCESS_TOUCH_THROTTLE_MS) {
      return;
    }
    ResponseCacheStore.lastTouchSentAt.set(safeKey, nowMs);
    if (ResponseCacheStore.lastTouchSentAt.size > 500) {
      const oldest: IteratorResult<string> = ResponseCacheStore.lastTouchSentAt.keys().next();
      if (!oldest.done && oldest.value !== undefined) {
        ResponseCacheStore.lastTouchSentAt.delete(oldest.value);
      }
    }
    LocalDatabase.touchCacheMetaAccess(safeKey, nowMs).catch(() => {
      // Ignore metadata touch error
    });
  }

  static clearAll(): Promise<void> {
    ResponseCacheStore.clearEpoch = ResponseCacheStore.clearEpoch + 1;
    ResponseCacheStore.clearTimers();
    ResponseCacheStore.pendingWrites.clear();
    ResponseCacheStore.clearMemoryCache();
    ResponseCacheStore.updatedAtCache.clear();
    ResponseCacheStore.lastTouchSentAt.clear();

    const next: Promise<void> = ResponseCacheStore.writeQueue.then(async () => {
      if (ResponseCacheStore.cacheDirPath.length > 0) {
        await ResponseCacheStore.removeDirectoryContentsSafe(ResponseCacheStore.cacheDirPath, false);
      }
      await LocalDatabase.clearAllCacheMeta();
    });
    ResponseCacheStore.writeQueue = next;
    return next;
  }

  private static async removeDirectoryContentsSafe(dirPath: string, removeDirItself: boolean): Promise<void> {
    try {
      const exists: boolean = await fs.access(dirPath);
      if (!exists) {
        return;
      }
      const entries: string[] = await fs.listFile(dirPath);
      for (let i: number = 0; i < entries.length; i++) {
        try {
          await fs.unlink(`${dirPath}/${entries[i]}`);
        } catch (e) {
          // Ignore single entry unlink failure
        }
      }
      if (removeDirItself) {
        await fs.rmdir(dirPath);
      }
    } catch (e) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed to clean directory %{public}s', dirPath);
    }
  }

  // ==================== Metadata / Freshness / Stats ====================

  static async getEntryAgeMinutesAsync(key: string): Promise<number> {
    if (key.length === 0) {
      return Number.MAX_SAFE_INTEGER;
    }
    const safeKey: string = ResponseCacheStore.sanitizeKey(key);
    const inMemTs: number | undefined = ResponseCacheStore.updatedAtCache.get(safeKey);
    if (inMemTs !== undefined && inMemTs > 0) {
      const ageMs: number = Date.now() - inMemTs;
      return ageMs > 0 ? ageMs / 60000 : 0;
    }
    const meta: CacheMetaRecord | null = await LocalDatabase.getCacheMeta(safeKey);
    if (meta !== null && meta.updatedAt > 0) {
      ResponseCacheStore.updatedAtCache.set(safeKey, meta.updatedAt);
      const ageMs: number = Date.now() - meta.updatedAt;
      return ageMs > 0 ? ageMs / 60000 : 0;
    }
    const ready: boolean = await ResponseCacheStore.ensureReady();
    if (!ready) {
      return Number.MAX_SAFE_INTEGER;
    }
    const path: string = ResponseCacheStore.filePathForSafeKey(safeKey);
    if (path.length === 0) {
      return Number.MAX_SAFE_INTEGER;
    }
    try {
      const exists: boolean = await fs.access(path);
      if (!exists) {
        return Number.MAX_SAFE_INTEGER;
      }
      const stat: fs.Stat = await fs.stat(path);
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

  static async isFreshAsync(key: string, maxAgeMinutes: number): Promise<boolean> {
    if (maxAgeMinutes <= 0) {
      return false;
    }
    const age: number = await ResponseCacheStore.getEntryAgeMinutesAsync(key);
    return age <= maxAgeMinutes;
  }

  static async getEntryCountAsync(): Promise<number> {
    const stats: CacheMetaStats = await LocalDatabase.getCacheMetaStats();
    if (stats.entryCount > 0 || ResponseCacheStore.cacheDirPath.length === 0) {
      return stats.entryCount + ResponseCacheStore.pendingWrites.size;
    }
    const ready: boolean = await ResponseCacheStore.ensureReady();
    if (!ready) {
      return ResponseCacheStore.pendingWrites.size;
    }
    try {
      const entries: string[] = await fs.listFile(ResponseCacheStore.cacheDirPath);
      return entries.length;
    } catch (e) {
      return ResponseCacheStore.pendingWrites.size;
    }
  }

  static async getTotalSizeKbAsync(): Promise<number> {
    const stats: CacheMetaStats = await LocalDatabase.getCacheMetaStats();
    if (stats.totalBytes > 0) {
      return Math.round(stats.totalBytes / 1024);
    }
    const ready: boolean = await ResponseCacheStore.ensureReady();
    if (!ready) {
      return 0;
    }
    try {
      const entries: string[] = await fs.listFile(ResponseCacheStore.cacheDirPath);
      let totalBytes: number = 0;
      for (let i: number = 0; i < entries.length; i++) {
        try {
          const stat: fs.Stat = await fs.stat(`${ResponseCacheStore.cacheDirPath}/${entries[i]}`);
          if (stat.size > 0) {
            totalBytes += stat.size;
          }
        } catch (e) {
          // Ignore single stat error
        }
      }
      return Math.round(totalBytes / 1024);
    } catch (e) {
      return 0;
    }
  }

  // ==================== C3 SQL-Backed Eviction ====================

  /**
   * Pure eviction selector (ordered by lastAccessAt ascending):
   * 1) evict entries older than maxAgeMs (based on updatedAt);
   * 2) evict least-recently-accessed remaining entries until count <= maxEntries and bytes <= maxBytes.
   */
  static selectKeysToEvict(
    metasAscByAccess: CacheMetaRecord[],
    nowMs: number,
    maxEntries: number,
    maxBytes: number,
    maxAgeMs: number
  ): string[] {
    const toEvict: string[] = [];
    const alive: CacheMetaRecord[] = [];
    let totalBytes: number = 0;

    for (let i: number = 0; i < metasAscByAccess.length; i++) {
      const item: CacheMetaRecord = metasAscByAccess[i];
      if (maxAgeMs > 0 && item.updatedAt > 0 && nowMs - item.updatedAt > maxAgeMs) {
        toEvict.push(item.cacheKey);
      } else {
        alive.push(item);
        totalBytes += item.sizeBytes > 0 ? item.sizeBytes : 0;
      }
    }

    let keptCount: number = alive.length;
    for (let i: number = 0; i < alive.length; i++) {
      if (keptCount <= maxEntries && totalBytes <= maxBytes) {
        break;
      }
      const victim: CacheMetaRecord = alive[i];
      toEvict.push(victim.cacheKey);
      keptCount -= 1;
      totalBytes -= victim.sizeBytes > 0 ? victim.sizeBytes : 0;
    }
    return toEvict;
  }

  static scheduleDeferredEviction(delayMs: number): void {
    if (ResponseCacheStore.evictTimer >= 0) {
      return;
    }
    ResponseCacheStore.evictTimer = setTimeout(() => {
      ResponseCacheStore.evictTimer = -1;
      ResponseCacheStore.runEvictionAsync().catch(() => {
        // Ignore background eviction error
      });
    }, delayMs);
  }

  static async runEvictionAsync(): Promise<number> {
    if (ResponseCacheStore.evictionRunning) {
      return 0;
    }
    ResponseCacheStore.evictionRunning = true;
    try {
      const ready: boolean = await ResponseCacheStore.ensureReady();
      if (!ready) {
        return 0;
      }
      const metas: CacheMetaRecord[] = await LocalDatabase.getAllCacheMetasOrderByAccessAsc();
      const nowMs: number = Date.now();
      const evictKeys: string[] = ResponseCacheStore.selectKeysToEvict(
        metas,
        nowMs,
        RESP_CACHE_MAX_DISK_ENTRIES,
        RESP_CACHE_MAX_DISK_BYTES,
        RESP_CACHE_MAX_AGE_MS
      );
      if (evictKeys.length > 0) {
        const metaMap: Map<string, string> = new Map<string, string>();
        for (let i: number = 0; i < metas.length; i++) {
          metaMap.set(metas[i].cacheKey, metas[i].fileName);
        }
        for (let i: number = 0; i < evictKeys.length; i++) {
          const key: string = evictKeys[i];
          if (ResponseCacheStore.pendingWrites.has(key)) {
            continue;
          }
          const fileName: string = metaMap.get(key) ?? ResponseCacheStore.fileNameForSafeKey(key);
          try {
            await fs.unlink(`${ResponseCacheStore.cacheDirPath}/${fileName}`);
          } catch (e) {
            // File may already be deleted
          }
          ResponseCacheStore.removeMemory(key);
          ResponseCacheStore.updatedAtCache.delete(key);
          ResponseCacheStore.lastTouchSentAt.delete(key);
        }
        await LocalDatabase.deleteCacheMetaByKeys(evictKeys);
      }
      await ResponseCacheStore.cleanupOrphanFiles(metas, nowMs);
      return evictKeys.length;
    } finally {
      ResponseCacheStore.evictionRunning = false;
    }
  }

  private static async cleanupOrphanFiles(metas: CacheMetaRecord[], nowMs: number): Promise<void> {
    if (ResponseCacheStore.cacheDirPath.length === 0) {
      return;
    }
    const knownFiles: Set<string> = new Set<string>();
    for (let i: number = 0; i < metas.length; i++) {
      knownFiles.add(metas[i].fileName);
    }
    ResponseCacheStore.pendingWrites.forEach((_val: string, key: string) => {
      knownFiles.add(ResponseCacheStore.fileNameForSafeKey(key));
    });
    try {
      const entries: string[] = await fs.listFile(ResponseCacheStore.cacheDirPath);
      for (let i: number = 0; i < entries.length; i++) {
        const name: string = entries[i];
        const fullPath: string = `${ResponseCacheStore.cacheDirPath}/${name}`;
        if (knownFiles.has(name)) {
          continue;
        }
        try {
          const stat: fs.Stat = await fs.stat(fullPath);
          const rawMtime: number = stat.mtime;
          const mtimeMs: number = rawMtime > 1000000000000 ? rawMtime : rawMtime * 1000;
          if (name.endsWith('.tmp') && nowMs - mtimeMs > 5 * 60 * 1000) {
            await fs.unlink(fullPath);
          } else if (nowMs - mtimeMs > 60 * 60 * 1000 && !knownFiles.has(name)) {
            await fs.unlink(fullPath);
          }
        } catch (e) {
          // Ignore single orphan error
        }
      }
    } catch (e) {
      // Ignore listFile failure
    }
  }

  static resetForTests(): void {
    ResponseCacheStore.clearEpoch = ResponseCacheStore.clearEpoch + 1;
    ResponseCacheStore.clearTimers();
    ResponseCacheStore.pendingWrites.clear();
    ResponseCacheStore.clearMemoryCache();
    ResponseCacheStore.updatedAtCache.clear();
    ResponseCacheStore.lastTouchSentAt.clear();
    ResponseCacheStore.cacheDirPath = '';
    ResponseCacheStore.legacyFilesDirPath = '';
    ResponseCacheStore.initPromise = null;
    ResponseCacheStore.dirReady = false;
  }
}
