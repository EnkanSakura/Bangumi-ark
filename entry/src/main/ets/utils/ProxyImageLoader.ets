import { image } from '@kit.ImageKit';
import { fileIo as fs, fileUri } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HttpClient } from './HttpClient';
import { ResponseCacheStore } from './ResponseCacheStore';

const LOG_DOMAIN: number = 0x0B60;
const LOG_TAG: string = 'BgmProxyImg';
const IMAGE_CACHE_DIR_NAME: string = 'bgm_proxy_image_cache';
const MAX_MEMORY_IMAGES: number = 140;
export const PROXY_IMAGE_MAX_MEMORY_BYTES: number = 64 * 1024 * 1024;
const MAX_DISK_CACHE_BYTES: number = 100 * 1024 * 1024;
const MAX_IMAGE_FILE_BYTES: number = 16 * 1024 * 1024;
const STARTUP_EVICT_DELAY_MS: number = 5000;

interface DiskEntryInfo {
  name: string;
  size: number;
  mtimeMs: number;
}

/**
 * Custom-proxy image loader with:
 * - Bounded in-memory PixelMap LRU + ref-counted safe release (prevents releasing active UI PixelMaps).
 * - Sandbox cacheDir raw-bytes disk cache (atomic tmp+rename, 100 MB eviction cap).
 */
export class ProxyImageLoader {
  private static cacheDirPath: string = '';
  private static initPromise: Promise<void> | null = null;
  private static dirReady: boolean = false;

  private static cache: Map<string, image.PixelMap> = new Map<string, image.PixelMap>();
  private static byteSizes: Map<string, number> = new Map<string, number>();
  private static totalMemoryBytes: number = 0;
  private static inflight: Map<string, Promise<image.PixelMap | null>> = new Map<string, Promise<image.PixelMap | null>>();
  private static inflightFiles: Map<string, Promise<string>> = new Map<string, Promise<string>>();

  private static refCounts: Map<string, number> = new Map<string, number>();
  private static pendingRelease: Map<string, image.PixelMap> = new Map<string, image.PixelMap>();

  private static writeQueue: Promise<void> = Promise.resolve();
  private static clearEpoch: number = 0;
  private static evictTimer: number = -1;
  private static evictionRunning: boolean = false;

  static setCacheDir(cacheDir: string): void {
    if (cacheDir.length > 0) {
      ProxyImageLoader.cacheDirPath = `${cacheDir}/${IMAGE_CACHE_DIR_NAME}`;
    }
  }

  static init(cacheDir: string): Promise<void> {
    ProxyImageLoader.setCacheDir(cacheDir);
    if (ProxyImageLoader.initPromise !== null) {
      return ProxyImageLoader.initPromise;
    }
    ProxyImageLoader.initPromise = ProxyImageLoader.ensureDirAsync().then(() => {
      ProxyImageLoader.scheduleDeferredEviction(STARTUP_EVICT_DELAY_MS);
    });
    return ProxyImageLoader.initPromise;
  }

  private static async ensureDirAsync(): Promise<boolean> {
    if (ProxyImageLoader.dirReady && ProxyImageLoader.cacheDirPath.length > 0) {
      return true;
    }
    if (ProxyImageLoader.cacheDirPath.length === 0) {
      return false;
    }
    try {
      const exists: boolean = await fs.access(ProxyImageLoader.cacheDirPath);
      if (!exists) {
        await fs.mkdir(ProxyImageLoader.cacheDirPath, true);
      }
      ProxyImageLoader.dirReady = true;
      return true;
    } catch (e) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed to ensure proxy image cache dir');
      return false;
    }
  }

  static isAnimatedCandidateUrl(url: string): boolean {
    if (url.length === 0) {
      return false;
    }
    const qIdx: number = url.indexOf('?');
    const hIdx: number = url.indexOf('#');
    let endIdx: number = url.length;
    if (qIdx >= 0 && qIdx < endIdx) {
      endIdx = qIdx;
    }
    if (hIdx >= 0 && hIdx < endIdx) {
      endIdx = hIdx;
    }
    return url.substring(0, endIdx).toLowerCase().endsWith('.gif');
  }

  static animatedFileNameForUrl(url: string): string {
    return `${ResponseCacheStore.hashHex8(url)}_${url.length}.gif`;
  }

  private static animatedDiskPathForUrl(url: string): string {
    if (ProxyImageLoader.cacheDirPath.length === 0) {
      return '';
    }
    return `${ProxyImageLoader.cacheDirPath}/${ProxyImageLoader.animatedFileNameForUrl(url)}`;
  }

  /**
   * Download an animated image (GIF) through the active proxy to cacheDir and return a file:// URI
   * so Image / ImageSpan can play all animation frames instead of decoding frame 0 to a static PixelMap.
   */
  static async ensureLocalFileUri(url: string): Promise<string> {
    if (url.length === 0) {
      return '';
    }
    const running: Promise<string> | undefined = ProxyImageLoader.inflightFiles.get(url);
    if (running !== undefined) {
      return running;
    }
    const loadEpoch: number = ProxyImageLoader.clearEpoch;
    const task: Promise<string> = ProxyImageLoader.fetchOrReuseAnimatedFile(url, loadEpoch);
    ProxyImageLoader.inflightFiles.set(url, task);
    const result: string = await task;
    ProxyImageLoader.inflightFiles.delete(url);
    return result;
  }

  private static async fetchOrReuseAnimatedFile(url: string, loadEpoch: number): Promise<string> {
    const ready: boolean = await ProxyImageLoader.ensureDirAsync();
    if (!ready) {
      return '';
    }
    const targetPath: string = ProxyImageLoader.animatedDiskPathForUrl(url);
    if (targetPath.length === 0) {
      return '';
    }
    try {
      const exists: boolean = await fs.access(targetPath);
      if (exists) {
        const stat: fs.Stat = await fs.stat(targetPath);
        if (stat.size > 0 && stat.size <= MAX_IMAGE_FILE_BYTES) {
          return fileUri.getUriFromPath(targetPath);
        }
      }
    } catch (e) {
      // Fall through to network download
    }
    const netBuf: ArrayBuffer | null = await HttpClient.getBinary(url);
    if (netBuf === null || netBuf.byteLength === 0 || netBuf.byteLength > MAX_IMAGE_FILE_BYTES) {
      return '';
    }
    if (loadEpoch !== ProxyImageLoader.clearEpoch) {
      return '';
    }
    const tmpPath: string = `${targetPath}.${loadEpoch}.tmp`;
    try {
      const file: fs.File = await fs.open(tmpPath, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.WRITE_ONLY);
      try {
        await fs.write(file.fd, netBuf);
      } finally {
        await fs.close(file);
      }
      if (loadEpoch !== ProxyImageLoader.clearEpoch) {
        try {
          await fs.unlink(tmpPath);
        } catch (cleanupErr) {
          // Ignore temp cleanup failure
        }
        return '';
      }
      await fs.rename(tmpPath, targetPath);
      ProxyImageLoader.scheduleDeferredEviction(STARTUP_EVICT_DELAY_MS);
      return fileUri.getUriFromPath(targetPath);
    } catch (e) {
      try {
        const exists: boolean = await fs.access(tmpPath);
        if (exists) {
          await fs.unlink(tmpPath);
        }
      } catch (cleanupErr) {
        // Ignore temp cleanup failure
      }
      return '';
    }
  }

  static diskFileNameForUrl(url: string): string {
    return `${ResponseCacheStore.hashHex8(url)}_${url.length}.img`;
  }

  private static diskPathForUrl(url: string): string {
    if (ProxyImageLoader.cacheDirPath.length === 0) {
      return '';
    }
    return `${ProxyImageLoader.cacheDirPath}/${ProxyImageLoader.diskFileNameForUrl(url)}`;
  }

  // ==================== Ref-Counted Memory Lifecycle ====================

  static acquire(url: string): void {
    if (url.length === 0) {
      return;
    }
    const cur: number = ProxyImageLoader.refCounts.get(url) ?? 0;
    ProxyImageLoader.refCounts.set(url, cur + 1);
  }

  static releaseRef(url: string): void {
    if (url.length === 0) {
      return;
    }
    const cur: number = ProxyImageLoader.refCounts.get(url) ?? 0;
    if (cur <= 1) {
      ProxyImageLoader.refCounts.delete(url);
      const deferred: image.PixelMap | undefined = ProxyImageLoader.pendingRelease.get(url);
      if (deferred !== undefined) {
        ProxyImageLoader.pendingRelease.delete(url);
        ProxyImageLoader.safeReleasePixelMap(deferred);
      }
    } else {
      ProxyImageLoader.refCounts.set(url, cur - 1);
    }
  }

  static getRefCount(url: string): number {
    return ProxyImageLoader.refCounts.get(url) ?? 0;
  }

  static getPendingReleaseCount(): number {
    return ProxyImageLoader.pendingRelease.size;
  }

  private static safeReleasePixelMap(pm: image.PixelMap): void {
    try {
      pm.release();
    } catch (e) {
      // Ignore already-released PixelMap error
    }
  }

  private static evictMemoryEntry(url: string): void {
    const pm: image.PixelMap | undefined = ProxyImageLoader.cache.get(url);
    const oldBytes: number = ProxyImageLoader.byteSizes.get(url) ?? 0;
    ProxyImageLoader.cache.delete(url);
    ProxyImageLoader.byteSizes.delete(url);
    ProxyImageLoader.totalMemoryBytes = Math.max(0, ProxyImageLoader.totalMemoryBytes - oldBytes);
    if (pm === undefined) {
      return;
    }
    const refs: number = ProxyImageLoader.refCounts.get(url) ?? 0;
    if (refs > 0) {
      ProxyImageLoader.pendingRelease.set(url, pm);
    } else {
      ProxyImageLoader.safeReleasePixelMap(pm);
    }
  }

  /**
   * Pure helper: compute aspect-ratio-preserving desiredSize so max(w, h) <= maxEdgePx.
   * Returns null when no downsampling is needed (never upscales).
   */
  static computeDesiredSize(srcW: number, srcH: number, maxEdgePx: number): image.Size | null {
    if (maxEdgePx <= 0 || srcW <= 0 || srcH <= 0) {
      return null;
    }
    const maxDim: number = Math.max(srcW, srcH);
    if (maxDim <= maxEdgePx) {
      return null;
    }
    const scale: number = maxEdgePx / maxDim;
    return {
      width: Math.max(1, Math.round(srcW * scale)),
      height: Math.max(1, Math.round(srcH * scale))
    };
  }

  static getEstimatedCacheKb(): number {
    return Math.round(ProxyImageLoader.totalMemoryBytes / 1024);
  }

  static getCached(url: string): image.PixelMap | null {
    const hit: image.PixelMap | undefined = ProxyImageLoader.cache.get(url);
    if (hit !== undefined) {
      ProxyImageLoader.cache.delete(url);
      ProxyImageLoader.cache.set(url, hit);
      return hit;
    }
    return null;
  }

  static getCacheCount(): number {
    return ProxyImageLoader.cache.size;
  }

  /**
   * Release unreferenced PixelMaps from memory while keeping disk cache intact.
   * Safe to call on app background or memory pressure.
   */
  static releaseMemoryCache(): void {
    const keys: string[] = [];
    ProxyImageLoader.cache.forEach((_pm: image.PixelMap, key: string) => {
      keys.push(key);
    });
    for (let i: number = 0; i < keys.length; i++) {
      const key: string = keys[i];
      const refs: number = ProxyImageLoader.refCounts.get(key) ?? 0;
      if (refs === 0) {
        ProxyImageLoader.evictMemoryEntry(key);
      }
    }
  }

  /**
   * Clear memory PixelMaps (deferring release for any active UI refs) and wipe disk cache.
   */
  static clearCache(): Promise<void> {
    const keys: string[] = [];
    ProxyImageLoader.cache.forEach((_pm: image.PixelMap, key: string) => {
      keys.push(key);
    });
    for (let i: number = 0; i < keys.length; i++) {
      ProxyImageLoader.evictMemoryEntry(keys[i]);
    }
    ProxyImageLoader.clearEpoch = ProxyImageLoader.clearEpoch + 1;
    if (ProxyImageLoader.evictTimer >= 0) {
      clearTimeout(ProxyImageLoader.evictTimer);
      ProxyImageLoader.evictTimer = -1;
    }
    const next: Promise<void> = ProxyImageLoader.writeQueue.then(async () => {
      if (ProxyImageLoader.cacheDirPath.length === 0) {
        return;
      }
      try {
        const exists: boolean = await fs.access(ProxyImageLoader.cacheDirPath);
        if (!exists) {
          return;
        }
        const entries: string[] = await fs.listFile(ProxyImageLoader.cacheDirPath);
        for (let i: number = 0; i < entries.length; i++) {
          try {
            await fs.unlink(`${ProxyImageLoader.cacheDirPath}/${entries[i]}`);
          } catch (e) {
            // Ignore single file unlink error
          }
        }
      } catch (e) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed to clear proxy image disk cache');
      }
    });
    ProxyImageLoader.writeQueue = next;
    return next;
  }

  // ==================== Load (Memory -> Disk -> Network) ====================

  static async loadRawBytes(url: string): Promise<ArrayBuffer | null> {
    if (url.length === 0) {
      return null;
    }
    const diskBuf: ArrayBuffer | null = await ProxyImageLoader.readFromDisk(url);
    if (diskBuf !== null && diskBuf.byteLength > 0) {
      return diskBuf;
    }
    const netBuf: ArrayBuffer | null = await HttpClient.getBinary(url);
    if (netBuf === null || netBuf.byteLength === 0 || netBuf.byteLength > MAX_IMAGE_FILE_BYTES) {
      return null;
    }
    ProxyImageLoader.enqueueDiskWrite(url, netBuf, ProxyImageLoader.clearEpoch);
    return netBuf;
  }

  static async load(url: string, maxEdgePx: number = 0): Promise<image.PixelMap | null> {
    if (url.length === 0) {
      return null;
    }
    const existing: image.PixelMap | null = ProxyImageLoader.getCached(url);
    if (existing !== null) {
      return existing;
    }
    const running: Promise<image.PixelMap | null> | undefined = ProxyImageLoader.inflight.get(url);
    if (running !== undefined) {
      return running;
    }
    const loadEpoch: number = ProxyImageLoader.clearEpoch;
    const task: Promise<image.PixelMap | null> = ProxyImageLoader.fetchOrReadAndDecode(url, loadEpoch, maxEdgePx);
    ProxyImageLoader.inflight.set(url, task);
    const result: image.PixelMap | null = await task;
    ProxyImageLoader.inflight.delete(url);
    if (result !== null) {
      if (loadEpoch !== ProxyImageLoader.clearEpoch) {
        const refs: number = ProxyImageLoader.refCounts.get(url) ?? 0;
        if (refs === 0) {
          ProxyImageLoader.safeReleasePixelMap(result);
          return null;
        }
        ProxyImageLoader.pendingRelease.set(url, result);
        return result;
      }
      ProxyImageLoader.insertIntoMemory(url, result);
    }
    return result;
  }

  private static trimMemoryCache(): void {
    if (ProxyImageLoader.cache.size < MAX_MEMORY_IMAGES && ProxyImageLoader.totalMemoryBytes <= PROXY_IMAGE_MAX_MEMORY_BYTES) {
      return;
    }
    // Prefer evicting unreferenced LRU entries first to avoid churning active UI PixelMaps.
    const candidates: string[] = [];
    ProxyImageLoader.cache.forEach((_pm: image.PixelMap, key: string) => {
      candidates.push(key);
    });
    for (let i: number = 0; i < candidates.length; i++) {
      if (ProxyImageLoader.cache.size < MAX_MEMORY_IMAGES && ProxyImageLoader.totalMemoryBytes <= PROXY_IMAGE_MAX_MEMORY_BYTES) {
        break;
      }
      const key: string = candidates[i];
      if ((ProxyImageLoader.refCounts.get(key) ?? 0) === 0) {
        ProxyImageLoader.evictMemoryEntry(key);
      }
    }
    // If still over entry cap (e.g., many mounted items), defer-evict oldest entries safely via pendingRelease.
    while (ProxyImageLoader.cache.size >= MAX_MEMORY_IMAGES) {
      const oldest: IteratorResult<string> = ProxyImageLoader.cache.keys().next();
      if (oldest.done || oldest.value === undefined) {
        break;
      }
      ProxyImageLoader.evictMemoryEntry(oldest.value);
    }
  }

  private static insertIntoMemory(url: string, pm: image.PixelMap): void {
    const oldPending: image.PixelMap | undefined = ProxyImageLoader.pendingRelease.get(url);
    if (oldPending !== undefined && oldPending !== pm) {
      ProxyImageLoader.pendingRelease.delete(url);
      if ((ProxyImageLoader.refCounts.get(url) ?? 0) === 0) {
        ProxyImageLoader.safeReleasePixelMap(oldPending);
      }
    }
    const prev: image.PixelMap | undefined = ProxyImageLoader.cache.get(url);
    if (prev !== undefined) {
      const prevBytes: number = ProxyImageLoader.byteSizes.get(url) ?? 0;
      ProxyImageLoader.cache.delete(url);
      ProxyImageLoader.byteSizes.delete(url);
      ProxyImageLoader.totalMemoryBytes = Math.max(0, ProxyImageLoader.totalMemoryBytes - prevBytes);
      if (prev !== pm) {
        if ((ProxyImageLoader.refCounts.get(url) ?? 0) > 0) {
          ProxyImageLoader.pendingRelease.set(url, prev);
        } else {
          ProxyImageLoader.safeReleasePixelMap(prev);
        }
      }
    }
    let decodedBytes: number = 0;
    try {
      decodedBytes = pm.getPixelBytesNumber();
    } catch (e) {
      decodedBytes = 0;
    }
    const safeBytes: number = decodedBytes > 0 ? decodedBytes : 0;
    ProxyImageLoader.cache.set(url, pm);
    ProxyImageLoader.byteSizes.set(url, safeBytes);
    ProxyImageLoader.totalMemoryBytes += safeBytes;
    ProxyImageLoader.trimMemoryCache();
  }

  private static async fetchOrReadAndDecode(
    url: string,
    loadEpoch: number,
    maxEdgePx: number
  ): Promise<image.PixelMap | null> {
    const diskBuf: ArrayBuffer | null = await ProxyImageLoader.readFromDisk(url);
    if (diskBuf !== null && diskBuf.byteLength > 0) {
      const decodedFromDisk: image.PixelMap | null = await ProxyImageLoader.decodePixelMap(diskBuf, maxEdgePx);
      if (decodedFromDisk !== null) {
        return decodedFromDisk;
      }
      // Remove corrupted disk entry
      ProxyImageLoader.unlinkDiskSafe(url).catch(() => {});
    }
    const netBuf: ArrayBuffer | null = await HttpClient.getBinary(url);
    if (netBuf === null || netBuf.byteLength === 0 || netBuf.byteLength > MAX_IMAGE_FILE_BYTES) {
      return null;
    }
    const decoded: image.PixelMap | null = await ProxyImageLoader.decodePixelMap(netBuf, maxEdgePx);
    if (decoded !== null && loadEpoch === ProxyImageLoader.clearEpoch) {
      ProxyImageLoader.enqueueDiskWrite(url, netBuf, loadEpoch);
    }
    return decoded;
  }

  static async decodePixelMap(buf: ArrayBuffer, maxEdgePx: number = 0): Promise<image.PixelMap | null> {
    let source: image.ImageSource | null = null;
    try {
      source = image.createImageSource(buf);
      if (maxEdgePx > 0) {
        let info: image.ImageInfo | null = null;
        try {
          info = await source.getImageInfo();
        } catch (infoErr) {
          info = null;
        }
        if (info !== null) {
          const desired: image.Size | null = ProxyImageLoader.computeDesiredSize(
            info.size.width,
            info.size.height,
            maxEdgePx
          );
          if (desired !== null) {
            const opts: image.DecodingOptions = {
              desiredSize: desired
            };
            return await source.createPixelMap(opts);
          }
        }
      }
      const pm: image.PixelMap = await source.createPixelMap();
      return pm;
    } catch (e) {
      return null;
    } finally {
      if (source !== null) {
        try {
          source.release();
        } catch (e) {
          // Ignore release failure
        }
      }
    }
  }

  private static async readFromDisk(url: string): Promise<ArrayBuffer | null> {
    const ready: boolean = await ProxyImageLoader.ensureDirAsync();
    if (!ready) {
      return null;
    }
    const path: string = ProxyImageLoader.diskPathForUrl(url);
    if (path.length === 0) {
      return null;
    }
    try {
      const exists: boolean = await fs.access(path);
      if (!exists) {
        return null;
      }
      const stat: fs.Stat = await fs.stat(path);
      if (stat.size <= 0 || stat.size > MAX_IMAGE_FILE_BYTES) {
        return null;
      }
      const file: fs.File = await fs.open(path, fs.OpenMode.READ_ONLY);
      try {
        const buf: ArrayBuffer = new ArrayBuffer(stat.size);
        const readLen: number = await fs.read(file.fd, buf);
        if (readLen <= 0) {
          return null;
        }
        return readLen === stat.size ? buf : buf.slice(0, readLen);
      } finally {
        await fs.close(file);
      }
    } catch (e) {
      return null;
    }
  }

  private static enqueueDiskWrite(url: string, data: ArrayBuffer, writeEpoch: number): void {
    const next: Promise<void> = ProxyImageLoader.writeQueue.then(async () => {
      if (writeEpoch !== ProxyImageLoader.clearEpoch) {
        return;
      }
      const ready: boolean = await ProxyImageLoader.ensureDirAsync();
      if (!ready) {
        return;
      }
      const path: string = ProxyImageLoader.diskPathForUrl(url);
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
        if (writeEpoch !== ProxyImageLoader.clearEpoch) {
          try {
            await fs.unlink(tmpPath);
          } catch (e) {
            // Ignore cleanup failure
          }
          return;
        }
        await fs.rename(tmpPath, path);
        ProxyImageLoader.scheduleDeferredEviction(STARTUP_EVICT_DELAY_MS);
      } catch (e) {
        try {
          const exists: boolean = await fs.access(tmpPath);
          if (exists) {
            await fs.unlink(tmpPath);
          }
        } catch (cleanupErr) {
          // Ignore temp cleanup failure
        }
      }
    });
    ProxyImageLoader.writeQueue = next;
  }

  private static async unlinkDiskSafe(url: string): Promise<void> {
    const path: string = ProxyImageLoader.diskPathForUrl(url);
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

  // ==================== Disk Stats & Eviction ====================

  static async getDiskCacheCountAsync(): Promise<number> {
    const ready: boolean = await ProxyImageLoader.ensureDirAsync();
    if (!ready) {
      return 0;
    }
    try {
      const entries: string[] = await fs.listFile(ProxyImageLoader.cacheDirPath);
      let count: number = 0;
      for (let i: number = 0; i < entries.length; i++) {
        if (entries[i].endsWith('.img') || entries[i].endsWith('.gif')) {
          count += 1;
        }
      }
      return count;
    } catch (e) {
      return 0;
    }
  }

  static async getDiskCacheKbAsync(): Promise<number> {
    const ready: boolean = await ProxyImageLoader.ensureDirAsync();
    if (!ready) {
      return 0;
    }
    try {
      const entries: string[] = await fs.listFile(ProxyImageLoader.cacheDirPath);
      let totalBytes: number = 0;
      for (let i: number = 0; i < entries.length; i++) {
        if (!entries[i].endsWith('.img') && !entries[i].endsWith('.gif')) {
          continue;
        }
        try {
          const stat: fs.Stat = await fs.stat(`${ProxyImageLoader.cacheDirPath}/${entries[i]}`);
          if (stat.size > 0) {
            totalBytes += stat.size;
          }
        } catch (e) {
          // Ignore single stat failure
        }
      }
      return Math.round(totalBytes / 1024);
    } catch (e) {
      return 0;
    }
  }

  static scheduleDeferredEviction(delayMs: number): void {
    if (ProxyImageLoader.evictTimer >= 0) {
      return;
    }
    ProxyImageLoader.evictTimer = setTimeout(() => {
      ProxyImageLoader.evictTimer = -1;
      ProxyImageLoader.runDiskEvictionAsync().catch(() => {
        // Ignore eviction error
      });
    }, delayMs);
  }

  static async runDiskEvictionAsync(): Promise<number> {
    if (ProxyImageLoader.evictionRunning) {
      return 0;
    }
    ProxyImageLoader.evictionRunning = true;
    try {
      const ready: boolean = await ProxyImageLoader.ensureDirAsync();
      if (!ready) {
        return 0;
      }
      let entries: string[] = [];
      try {
        entries = await fs.listFile(ProxyImageLoader.cacheDirPath);
      } catch (e) {
        return 0;
      }
      const imgs: DiskEntryInfo[] = [];
      let totalBytes: number = 0;
      const nowMs: number = Date.now();
      let evictedCount: number = 0;

      for (let i: number = 0; i < entries.length; i++) {
        const name: string = entries[i];
        const fullPath: string = `${ProxyImageLoader.cacheDirPath}/${name}`;
        try {
          const stat: fs.Stat = await fs.stat(fullPath);
          const rawMtime: number = stat.mtime;
          const mtimeMs: number = rawMtime > 1000000000000 ? rawMtime : rawMtime * 1000;
          if (name.endsWith('.tmp') && nowMs - mtimeMs > 5 * 60 * 1000) {
            await fs.unlink(fullPath);
            continue;
          }
          if (!name.endsWith('.img') && !name.endsWith('.gif')) {
            continue;
          }
          const size: number = stat.size > 0 ? stat.size : 0;
          totalBytes += size;
          imgs.push({ name: name, size: size, mtimeMs: mtimeMs });
        } catch (e) {
          // Ignore single stat failure
        }
      }

      if (totalBytes <= MAX_DISK_CACHE_BYTES) {
        return 0;
      }
      imgs.sort((a: DiskEntryInfo, b: DiskEntryInfo): number => a.mtimeMs - b.mtimeMs);
      for (let i: number = 0; i < imgs.length && totalBytes > MAX_DISK_CACHE_BYTES; i++) {
        try {
          await fs.unlink(`${ProxyImageLoader.cacheDirPath}/${imgs[i].name}`);
          totalBytes -= imgs[i].size;
          evictedCount += 1;
        } catch (e) {
          // Ignore single unlink failure
        }
      }
      return evictedCount;
    } finally {
      ProxyImageLoader.evictionRunning = false;
    }
  }
}
