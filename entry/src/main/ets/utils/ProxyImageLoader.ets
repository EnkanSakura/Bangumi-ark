import { image } from '@kit.ImageKit';
import { HttpClient } from './HttpClient';

export class ProxyImageLoader {
  private static cache: Map<string, image.PixelMap> = new Map<string, image.PixelMap>();
  private static byteSizes: Map<string, number> = new Map<string, number>();
  private static inflight: Map<string, Promise<image.PixelMap | null>> = new Map<string, Promise<image.PixelMap | null>>();
  private static readonly MAX_CACHE_SIZE: number = 140;

  static getCached(url: string): image.PixelMap | null {
    const hit: image.PixelMap | undefined = ProxyImageLoader.cache.get(url);
    return hit !== undefined ? hit : null;
  }

  static getCacheCount(): number {
    return ProxyImageLoader.cache.size;
  }

  static getEstimatedCacheKb(): number {
    let total: number = 0;
    ProxyImageLoader.byteSizes.forEach((bytes: number) => {
      total = total + bytes;
    });
    return Math.round(total / 1024);
  }

  static clearCache(): void {
    ProxyImageLoader.cache.forEach((pm: image.PixelMap) => {
      try {
        pm.release();
      } catch (e) {
        // Ignore release error
      }
    });
    ProxyImageLoader.cache.clear();
    ProxyImageLoader.byteSizes.clear();
  }

  static async load(url: string): Promise<image.PixelMap | null> {
    if (url.length === 0) {
      return null;
    }
    const existing: image.PixelMap | undefined = ProxyImageLoader.cache.get(url);
    if (existing !== undefined) {
      return existing;
    }
    const running: Promise<image.PixelMap | null> | undefined = ProxyImageLoader.inflight.get(url);
    if (running !== undefined) {
      return running;
    }
    const task: Promise<image.PixelMap | null> = ProxyImageLoader.fetchAndDecode(url);
    ProxyImageLoader.inflight.set(url, task);
    const result: image.PixelMap | null = await task;
    ProxyImageLoader.inflight.delete(url);
    if (result !== null) {
      if (ProxyImageLoader.cache.size >= ProxyImageLoader.MAX_CACHE_SIZE) {
        const firstKey: IteratorResult<string> = ProxyImageLoader.cache.keys().next();
        if (!firstKey.done && firstKey.value !== undefined) {
          ProxyImageLoader.cache.delete(firstKey.value);
          ProxyImageLoader.byteSizes.delete(firstKey.value);
        }
      }
      ProxyImageLoader.cache.set(url, result);
    }
    return result;
  }

  private static async fetchAndDecode(url: string): Promise<image.PixelMap | null> {
    const buf: ArrayBuffer | null = await HttpClient.getBinary(url);
    if (buf === null || buf.byteLength === 0) {
      return null;
    }
    ProxyImageLoader.byteSizes.set(url, buf.byteLength);
    let source: image.ImageSource | null = null;
    try {
      source = image.createImageSource(buf);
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
}