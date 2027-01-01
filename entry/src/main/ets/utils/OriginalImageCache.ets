import { fileIo as fs } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HttpClient } from './HttpClient';
import { CacheMetaStats, LocalDatabase, OriginalImageMetaRecord } from './LocalDatabase';
import { ResponseCacheStore } from './ResponseCacheStore';

const LOG_DOMAIN: number = 0x0B60;
const LOG_TAG: string = 'BgmOrigImg';

const ORIGINAL_CACHE_DIR_NAME: string = 'bgm_original_image_cache';
const TEMP_SHARE_DIR_NAME: string = 'bgm_hd_share';
const MAX_ORIGINAL_FILE_BYTES: number = 24 * 1024 * 1024;
const ACCESS_TOUCH_THROTTLE_MS: number = 60 * 1000;
const STARTUP_EVICT_DELAY_MS: number = 4000;

export const ORIG_CACHE_MAX_MEMORY_ENTRIES: number = 3;
export const ORIG_CACHE_MAX_MEMORY_BYTES: number = 16 * 1024 * 1024;
export const ORIG_CACHE_MAX_DISK_ENTRIES: number = 60;
export const ORIG_CACHE_MAX_DISK_BYTES: number = 150 * 1024 * 1024;
export const ORIG_CACHE_MAX_AGE_MS: number = 7 * 24 * 60 * 60 * 1000;

export const TEMP_SHARE_MAX_AGE_MS: number = 10 * 60 * 1000;
export const TEMP_SHARE_MAX_BYTES: number = 30 * 1024 * 1024;

interface TempFileInfo {
  name: string;
  size: number;
  mtimeMs: number;
}

/**
 * Pure helper: determine which original image metadata entries should be evicted.
 * Evicts idle-expired entries first, then oldest lastAccessAt until count and total bytes fit limits.
 */
export function selectOriginalEvictionCandidates(
  metas: OriginalImageMetaRecord[],
  nowMs: number,
  maxAgeMs: number,
  maxEntries: number,
  maxBytes: number
): OriginalImageMetaRecord[] {
  const sorted: OriginalImageMetaRecord[] = metas.slice().sort(
    (a: OriginalImageMetaRecord, b: OriginalImageMetaRecord): number => a.lastAccessAt - b.lastAccessAt
  );
  const toEvict: OriginalImageMetaRecord[] = [];
  const alive: OriginalImageMetaRecord[] = [];
  let aliveBytes: number = 0;

  for (let i: number = 0; i < sorted.length; i++) {
    const rec: OriginalImageMetaRecord = sorted[i];
    const ageMs: number = nowMs - rec.lastAccessAt;
    if (maxAgeMs > 0 && ageMs > maxAgeMs) {
      toEvict.push(rec);
    } else {
      alive.push(rec);
      aliveBytes += rec.sizeBytes > 0 ? rec.sizeBytes : 0;
    }
  }

  let aliveCount: number = alive.length;
  for (let i: number = 0; i < alive.length; i++) {
    const overCount: boolean = maxEntries >= 0 && aliveCount > maxEntries;
    const overBytes: boolean = maxBytes >= 0 && aliveBytes > maxBytes;
    if (!overCount && !overBytes) {
      break;
    }
    const victim: OriginalImageMetaRecord = alive[i];
    toEvict.push(victim);
    aliveCount -= 1;
    aliveBytes = Math.max(0, aliveBytes - (victim.sizeBytes > 0 ? victim.sizeBytes : 0));
  }
  return toEvict;
}

/**
 * Dedicated full-resolution (/l/) image cache isolated from Thumbnail ProxyImageLoader (A1 / C3 / D1):
 * - Tiny bounded in-memory compressed-bytes LRU (3 entries / 16 MB) cleared immediately on background / low memory.
 * - Persistent cacheDir/bgm_original_image_cache/ backed by RelationalStore original_image_meta (true LRU).
 * - Lifecycle eviction by TTL (7d), count (60), total bytes (150 MB), plus background/destroy cleanup
 *   of expired cacheDir/bgm_hd_share/ temporary files (> 10 min / > 30 MB).
 */
export class OriginalImageCache {
  private static originalDirPath: string = '';
  private static tempShareDirPath: string = '';
  private static initPromise: Promise<void> | null = null;
  private static dirReady: boolean = false;

  private static memoryBytes: Map<string, ArrayBuffer> = new Map<string, ArrayBuffer>();
  private static totalMemoryBytes: number = 0;
  private static inflight: Map<string, Promise<ArrayBuffer | null>> = new Map<string, Promise<ArrayBuffer | null>>();
  private static lastTouchMs: Map<string, number> = new Map<string, number>();

  private static writeQueue: Promise<void> = Promise.resolve();
  private static clearEpoch: number = 0;
  private static evictTimer: number = -1;
  private static evictionRunning: boolean = false;

  static setCacheDir(cacheDir: string): void {
    if (cacheDir.length > 0) {
      OriginalImageCache.originalDirPath = `${cacheDir}/${ORIGINAL_CACHE_DIR_NAME}`;
      OriginalImageCache.tempShareDirPath = `${cacheDir}/${TEMP_SHARE_DIR_NAME}`;
    }
  }

  static getTempShareDir(): string {
    return OriginalImageCache.tempShareDirPath;
  }

  static init(cacheDir: string): Promise<void> {
    OriginalImageCache.setCacheDir(cacheDir);
    if (OriginalImageCache.initPromise !== null) {
      return OriginalImageCache.initPromise;
    }
    const pending: Promise<void> = OriginalImageCache.ensureDirAsync().then(() => {
      OriginalImageCache.scheduleDeferredEviction(STARTUP_EVICT_DELAY_MS);
    });
    OriginalImageCache.initPromise = pending;
    return pending;
  }

  static cacheKeyForUrl(url: string): string {
    return `${ResponseCacheStore.hashHex8(url)}_${url.length}`;
  }

  static fileNameForKey(cacheKey: string): string {
    return `${cacheKey}.orig`;
  }

  private static diskPathForKey(cacheKey: string): string {
    if (OriginalImageCache.originalDirPath.length === 0) {
      return '';
    }
    return `${OriginalImageCache.originalDirPath}/${OriginalImageCache.fileNameForKey(cacheKey)}`;
  }

  private static async ensureDirAsync(): Promise<boolean> {
    if (OriginalImageCache.dirReady && OriginalImageCache.originalDirPath.length > 0) {
      return true;
    }
    if (OriginalImageCache.originalDirPath.length === 0) {
      return false;
    }
    try {
      const exists: boolean = await fs.access(OriginalImageCache.originalDirPath);
      if (!exists) {
        await fs.mkdir(OriginalImageCache.originalDirPath, true);
      }
      OriginalImageCache.dirReady = true;
      return true;
    } catch (e) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed to ensure original image cache dir');
      return false;
    }
  }

  // ==================== Bounded Hot Memory Byte LRU ====================

  static getMemoryCount(): number {
    return OriginalImageCache.memoryBytes.size;
  }

  static getMemoryBytes(): number {
    return OriginalImageCache.totalMemoryBytes;
  }

  private static getFromMemory(url: string): ArrayBuffer | null {
    const hit: ArrayBuffer | undefined = OriginalImageCache.memoryBytes.get(url);
    if (hit !== undefined) {
      OriginalImageCache.memoryBytes.delete(url);
      OriginalImageCache.memoryBytes.set(url, hit);
      return hit;
    }
    return null;
  }

  private static putIntoMemory(url: string, data: ArrayBuffer): void {
    if (data.byteLength <= 0 || data.byteLength > ORIG_CACHE_MAX_MEMORY_BYTES) {
      return;
    }
    const prev: ArrayBuffer | undefined = OriginalImageCache.memoryBytes.get(url);
    if (prev !== undefined) {
      OriginalImageCache.memoryBytes.delete(url);
      OriginalImageCache.totalMemoryBytes = Math.max(0, OriginalImageCache.totalMemoryBytes - prev.byteLength);
    }
    OriginalImageCache.memoryBytes.set(url, data);
    OriginalImageCache.totalMemoryBytes += data.byteLength;
    while (
      OriginalImageCache.memoryBytes.size > ORIG_CACHE_MAX_MEMORY_ENTRIES ||
      OriginalImageCache.totalMemoryBytes > ORIG_CACHE_MAX_MEMORY_BYTES
    ) {
      const oldest: IteratorResult<string> = OriginalImageCache.memoryBytes.keys().next();
      if (oldest.done || oldest.value === undefined) {
        break;
      }
      const victim: ArrayBuffer | undefined = OriginalImageCache.memoryBytes.get(oldest.value);
      OriginalImageCache.memoryBytes.delete(oldest.value);
      if (victim !== undefined) {
        OriginalImageCache.totalMemoryBytes = Math.max(0, OriginalImageCache.totalMemoryBytes - victim.byteLength);
      }
    }
  }

  static releaseMemoryCache(): void {
    const count: number = OriginalImageCache.memoryBytes.size;
    OriginalImageCache.memoryBytes.clear();
    OriginalImageCache.totalMemoryBytes = 0;
    if (count > 0) {
      hilog.info(LOG_DOMAIN, LOG_TAG, 'Released %{public}d hot original image buffers from memory', count);
    }
  }

  // ==================== Cache Hit / Load ====================

  private static touchAccessThrottled(cacheKey: string, nowMs: number): void {
    const prev: number = OriginalImageCache.lastTouchMs.get(cacheKey) ?? 0;
    if (nowMs - prev < ACCESS_TOUCH_THROTTLE_MS) {
      return;
    }
    OriginalImageCache.lastTouchMs.set(cacheKey, nowMs);
    LocalDatabase.touchOriginalImageAccess(cacheKey, nowMs).catch(() => {
      // Ignore metadata touch failure
    });
  }

  static async getCached(url: string): Promise<ArrayBuffer | null> {
    if (url.length === 0) {
      return null;
    }
    const cacheKey: string = OriginalImageCache.cacheKeyForUrl(url);
    const nowMs: number = Date.now();
    const memHit: ArrayBuffer | null = OriginalImageCache.getFromMemory(url);
    if (memHit !== null && memHit.byteLength > 0) {
      OriginalImageCache.touchAccessThrottled(cacheKey, nowMs);
      return memHit;
    }
    const diskHit: ArrayBuffer | null = await OriginalImageCache.readFromDisk(cacheKey, nowMs);
    if (diskHit !== null && diskHit.byteLength > 0) {
      OriginalImageCache.putIntoMemory(url, diskHit);
      return diskHit;
    }
    return null;
  }

  static async load(url: string): Promise<ArrayBuffer | null> {
    if (url.length === 0) {
      return null;
    }
    const cached: ArrayBuffer | null = await OriginalImageCache.getCached(url);
    if (cached !== null && cached.byteLength > 0) {
      return cached;
    }
    const running: Promise<ArrayBuffer | null> | undefined = OriginalImageCache.inflight.get(url);
    if (running !== undefined) {
      return running;
    }
    const loadEpoch: number = OriginalImageCache.clearEpoch;
    const task: Promise<ArrayBuffer | null> = OriginalImageCache.fetchAndStore(url, loadEpoch);
    OriginalImageCache.inflight.set(url, task);
    const result: ArrayBuffer | null = await task;
    OriginalImageCache.inflight.delete(url);
    return result;
  }

  private static async fetchAndStore(url: string, loadEpoch: number): Promise<ArrayBuffer | null> {
    const netBuf: ArrayBuffer | null = await HttpClient.getBinary(url);
    if (netBuf === null || netBuf.byteLength === 0 || netBuf.byteLength > MAX_ORIGINAL_FILE_BYTES) {
      return null;
    }
    if (loadEpoch === OriginalImageCache.clearEpoch) {
      OriginalImageCache.putIntoMemory(url, netBuf);
      OriginalImageCache.enqueueDiskWrite(url, netBuf, loadEpoch);
    }
    return netBuf;
  }

  private static async readFromDisk(cacheKey: string, nowMs: number): Promise<ArrayBuffer | null> {
    const ready: boolean = await OriginalImageCache.ensureDirAsync();
    if (!ready) {
      return null;
    }
    const path: string = OriginalImageCache.diskPathForKey(cacheKey);
    if (path.length === 0) {
      return null;
    }
    const meta: OriginalImageMetaRecord | null = await LocalDatabase.getOriginalImageMeta(cacheKey);
    if (meta !== null && nowMs - meta.lastAccessAt > ORIG_CACHE_MAX_AGE_MS) {
      OriginalImageCache.unlinkPathSafe(path).catch(() => {});
      LocalDatabase.deleteOriginalImageMetaByKeys([cacheKey]).catch(() => {});
      return null;
    }
    try {
      const exists: boolean = await fs.access(path);
      if (!exists) {
        if (meta !== null) {
          LocalDatabase.deleteOriginalImageMetaByKeys([cacheKey]).catch(() => {});
        }
        return null;
      }
      const stat: fs.Stat = await fs.stat(path);
      if (stat.size <= 0 || stat.size > MAX_ORIGINAL_FILE_BYTES) {
        return null;
      }
      const file: fs.File = await fs.open(path, fs.OpenMode.READ_ONLY);
      try {
        const buf: ArrayBuffer = new ArrayBuffer(stat.size);
        const readLen: number = await fs.read(file.fd, buf);
        if (readLen <= 0) {
          return null;
        }
        const finalBuf: ArrayBuffer = readLen === stat.size ? buf : buf.slice(0, readLen);
        if (meta === null) {
          const fileName: string = OriginalImageCache.fileNameForKey(cacheKey);
          LocalDatabase.upsertOriginalImageMeta(
            new OriginalImageMetaRecord(cacheKey, fileName, finalBuf.byteLength, nowMs, nowMs)
          ).catch(() => {});
        } else {
          OriginalImageCache.touchAccessThrottled(cacheKey, nowMs);
        }
        return finalBuf;
      } finally {
        await fs.close(file);
      }
    } catch (e) {
      return null;
    }
  }

  private static enqueueDiskWrite(url: string, data: ArrayBuffer, writeEpoch: number): void {
    const next: Promise<void> = OriginalImageCache.writeQueue.then(async () => {
      if (writeEpoch !== OriginalImageCache.clearEpoch) {
        return;
      }
      const ready: boolean = await OriginalImageCache.ensureDirAsync();
      if (!ready) {
        return;
      }
      const cacheKey: string = OriginalImageCache.cacheKeyForUrl(url);
      const fileName: string = OriginalImageCache.fileNameForKey(cacheKey);
      const path: string = OriginalImageCache.diskPathForKey(cacheKey);
      if (path.length === 0) {
        return;
      }
      const tmpPath: string = `${path}.${writeEpoch}.tmp`;
      try {
        const file: fs.File = await fs.open(tmpPath, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.WRITE_ONLY);
        try {
          await fs.write(file.fd, data);
        } finally {
          await fs.close(file);
        }
        if (writeEpoch !== OriginalImageCache.clearEpoch) {
          await OriginalImageCache.unlinkPathSafe(tmpPath);
          return;
        }
        await fs.rename(tmpPath, path);
        const nowMs: number = Date.now();
        OriginalImageCache.lastTouchMs.set(cacheKey, nowMs);
        await LocalDatabase.upsertOriginalImageMeta(
          new OriginalImageMetaRecord(cacheKey, fileName, data.byteLength, nowMs, nowMs)
        );
        OriginalImageCache.scheduleDeferredEviction(STARTUP_EVICT_DELAY_MS);
      } catch (e) {
        await OriginalImageCache.unlinkPathSafe(tmpPath);
      }
    });
    OriginalImageCache.writeQueue = next;
  }

  private static async unlinkPathSafe(path: string): Promise<void> {
    if (path.length === 0) {
      return;
    }
    try {
      const exists: boolean = await fs.access(path);
      if (exists) {
        await fs.unlink(path);
      }
    } catch (e) {
      // Ignore unlink failure
    }
  }

  // ==================== Lifecycle Eviction & Cleanup ====================

  static scheduleDeferredEviction(delayMs: number): void {
    if (OriginalImageCache.evictTimer >= 0) {
      return;
    }
    OriginalImageCache.evictTimer = setTimeout(() => {
      OriginalImageCache.evictTimer = -1;
      OriginalImageCache.runEvictionAsync(false).catch(() => {
        // Ignore eviction error
      });
    }, delayMs);
  }

  static async runEvictionAsync(tighten: boolean = false): Promise<number> {
    if (OriginalImageCache.evictionRunning) {
      return 0;
    }
    OriginalImageCache.evictionRunning = true;
    try {
      let evictedCount: number = 0;
      const nowMs: number = Date.now();
      const ready: boolean = await OriginalImageCache.ensureDirAsync();
      if (ready) {
        const metas: OriginalImageMetaRecord[] = await LocalDatabase.getAllOriginalImageMetasOrderByAccessAsc();
        const maxEntries: number = tighten ? Math.floor(ORIG_CACHE_MAX_DISK_ENTRIES / 2) : ORIG_CACHE_MAX_DISK_ENTRIES;
        const maxBytes: number = tighten ? Math.floor(ORIG_CACHE_MAX_DISK_BYTES / 2) : ORIG_CACHE_MAX_DISK_BYTES;
        const victims: OriginalImageMetaRecord[] = selectOriginalEvictionCandidates(
          metas,
          nowMs,
          ORIG_CACHE_MAX_AGE_MS,
          maxEntries,
          maxBytes
        );

        const victimKeys: string[] = [];
        for (let i: number = 0; i < victims.length; i++) {
          victimKeys.push(victims[i].cacheKey);
          OriginalImageCache.lastTouchMs.delete(victims[i].cacheKey);
          await OriginalImageCache.unlinkPathSafe(`${OriginalImageCache.originalDirPath}/${victims[i].fileName}`);
          evictedCount += 1;
        }
        if (victimKeys.length > 0) {
          await LocalDatabase.deleteOriginalImageMetaByKeys(victimKeys);
        }

        // Remove stale orphan .tmp and untracked .orig files
        const trackedNames: Set<string> = new Set<string>();
        const victimSet: Set<string> = new Set<string>(victimKeys);
        for (let i: number = 0; i < metas.length; i++) {
          if (!victimSet.has(metas[i].cacheKey)) {
            trackedNames.add(metas[i].fileName);
          }
        }
        try {
          const entries: string[] = await fs.listFile(OriginalImageCache.originalDirPath);
          for (let i: number = 0; i < entries.length; i++) {
            const name: string = entries[i];
            const fullPath: string = `${OriginalImageCache.originalDirPath}/${name}`;
            if (name.endsWith('.tmp')) {
              try {
                const stat: fs.Stat = await fs.stat(fullPath);
                const mtimeMs: number = stat.mtime > 1000000000000 ? stat.mtime : stat.mtime * 1000;
                if (nowMs - mtimeMs > 5 * 60 * 1000) {
                  await fs.unlink(fullPath);
                }
              } catch (e) {
                // Ignore single file stat/unlink failure
              }
            } else if (name.endsWith('.orig') && !trackedNames.has(name)) {
              try {
                const stat: fs.Stat = await fs.stat(fullPath);
                const mtimeMs: number = stat.mtime > 1000000000000 ? stat.mtime : stat.mtime * 1000;
                if (nowMs - mtimeMs > ORIG_CACHE_MAX_AGE_MS) {
                  await fs.unlink(fullPath);
                  evictedCount += 1;
                }
              } catch (e) {
                // Ignore single file failure
              }
            }
          }
        } catch (e) {
          // Ignore directory list error
        }
      }

      const tempRemoved: number = await OriginalImageCache.cleanupTempShareDirAsync(
        tighten ? 0 : TEMP_SHARE_MAX_AGE_MS,
        TEMP_SHARE_MAX_BYTES
      );
      if (evictedCount > 0 || tempRemoved > 0) {
        hilog.info(
          LOG_DOMAIN,
          LOG_TAG,
          'Eviction complete: originals=%{public}d, tempShare=%{public}d, tighten=%{public}s',
          evictedCount,
          tempRemoved,
          tighten ? 'true' : 'false'
        );
      }
      return evictedCount;
    } finally {
      OriginalImageCache.evictionRunning = false;
    }
  }

  static async cleanupTempShareDirAsync(
    maxAgeMs: number = TEMP_SHARE_MAX_AGE_MS,
    maxBytes: number = TEMP_SHARE_MAX_BYTES
  ): Promise<number> {
    if (OriginalImageCache.tempShareDirPath.length === 0) {
      return 0;
    }
    try {
      const exists: boolean = await fs.access(OriginalImageCache.tempShareDirPath);
      if (!exists) {
        return 0;
      }
      const entries: string[] = await fs.listFile(OriginalImageCache.tempShareDirPath);
      const nowMs: number = Date.now();
      const kept: TempFileInfo[] = [];
      let totalBytes: number = 0;
      let removed: number = 0;

      for (let i: number = 0; i < entries.length; i++) {
        const name: string = entries[i];
        const fullPath: string = `${OriginalImageCache.tempShareDirPath}/${name}`;
        try {
          const stat: fs.Stat = await fs.stat(fullPath);
          const mtimeMs: number = stat.mtime > 1000000000000 ? stat.mtime : stat.mtime * 1000;
          if (maxAgeMs <= 0 || nowMs - mtimeMs > maxAgeMs) {
            await fs.unlink(fullPath);
            removed += 1;
          } else {
            const size: number = stat.size > 0 ? stat.size : 0;
            totalBytes += size;
            kept.push({ name: name, size: size, mtimeMs: mtimeMs });
          }
        } catch (e) {
          // Ignore single temp file error
        }
      }

      if (totalBytes > maxBytes) {
        kept.sort((a: TempFileInfo, b: TempFileInfo): number => a.mtimeMs - b.mtimeMs);
        for (let i: number = 0; i < kept.length && totalBytes > maxBytes; i++) {
          await OriginalImageCache.unlinkPathSafe(`${OriginalImageCache.tempShareDirPath}/${kept[i].name}`);
          totalBytes = Math.max(0, totalBytes - kept[i].size);
          removed += 1;
        }
      }
      return removed;
    } catch (e) {
      return 0;
    }
  }

  // ==================== Stats & Clear ====================

  static async getStatsAsync(): Promise<CacheMetaStats> {
    return await LocalDatabase.getOriginalImageMetaStats();
  }

  static clearAll(): Promise<void> {
    OriginalImageCache.releaseMemoryCache();
    OriginalImageCache.lastTouchMs.clear();
    OriginalImageCache.clearEpoch = OriginalImageCache.clearEpoch + 1;
    if (OriginalImageCache.evictTimer >= 0) {
      clearTimeout(OriginalImageCache.evictTimer);
      OriginalImageCache.evictTimer = -1;
    }
    const next: Promise<void> = OriginalImageCache.writeQueue.then(async () => {
      await LocalDatabase.clearAllOriginalImageMeta();
      await OriginalImageCache.clearDirectoryFiles(OriginalImageCache.originalDirPath);
      await OriginalImageCache.clearDirectoryFiles(OriginalImageCache.tempShareDirPath);
    });
    OriginalImageCache.writeQueue = next;
    return next;
  }

  private static async clearDirectoryFiles(dirPath: string): Promise<void> {
    if (dirPath.length === 0) {
      return;
    }
    try {
      const exists: boolean = await fs.access(dirPath);
      if (!exists) {
        return;
      }
      const entries: string[] = await fs.listFile(dirPath);
      for (let i: number = 0; i < entries.length; i++) {
        await OriginalImageCache.unlinkPathSafe(`${dirPath}/${entries[i]}`);
      }
    } catch (e) {
      // Ignore clear directory failure
    }
  }
}
