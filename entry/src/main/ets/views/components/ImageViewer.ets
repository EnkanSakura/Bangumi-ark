import { common } from '@kit.AbilityKit';
import { unifiedDataChannel, uniformTypeDescriptor } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { systemShare } from '@kit.ShareKit';
import { OriginalImageCache } from '../../utils/OriginalImageCache';
import { ProxyImageLoader } from '../../utils/ProxyImageLoader';
import { ResponseCacheStore } from '../../utils/ResponseCacheStore';
import { AppSessionStore } from '../../viewmodel/AppSessionStore';

const LOG_DOMAIN: number = 0x0B60;
const LOG_TAG: string = 'BgmImgViewer';
const VIEWER_CACHE_DIR_NAME: string = 'bgm_hd_share';
const VIEWER_MIN_SCALE: number = 1;
const VIEWER_MAX_SCALE: number = 4;
const VIEWER_ZOOM_LOCK_THRESHOLD: number = 1.02;
const VIEWER_DOUBLE_TAP_SCALE: number = 2;
const VIEWER_ACTION_ORIGINAL_TIMEOUT_MS: number = 8000;

export interface ImageViewerItem {
  previewUrl: string;
  originalUrl?: string;
  title?: string;
}

export interface ImageViewerTransform {
  scale: number;
  offsetX: number;
  offsetY: number;
}

interface ViewerAssetEntry {
  previewBytes: ArrayBuffer | null;
  previewUrl: string;
  originalBytes: ArrayBuffer | null;
  originalUrl: string;
  isOriginalLoaded: boolean;
  isLoadingOriginal: boolean;
  originalError: boolean;
  tempUri: string;
}

export function clampViewerIndex(index: number, total: number): number {
  if (total <= 0) {
    return 0;
  }
  const safeIdx: number = Number.isFinite(index) ? Math.floor(index) : 0;
  if (safeIdx < 0) {
    return 0;
  }
  if (safeIdx >= total) {
    return total - 1;
  }
  return safeIdx;
}

export function formatViewerCounter(currentIndex: number, total: number): string {
  if (total <= 0) {
    return '0/0';
  }
  return `${clampViewerIndex(currentIndex, total) + 1}/${total}`;
}

export function hasDistinctOriginalUrl(item: ImageViewerItem | undefined): boolean {
  if (item === undefined) {
    return false;
  }
  const orig: string = item.originalUrl ?? '';
  return orig.length > 0 && orig !== item.previewUrl;
}

export function clampViewerOffset(offset: number, viewSize: number, scale: number): number {
  if (scale <= VIEWER_ZOOM_LOCK_THRESHOLD || viewSize <= 0) {
    return 0;
  }
  const maxOffset: number = (viewSize * (scale - 1)) / 2;
  if (offset > maxOffset) {
    return maxOffset;
  }
  if (offset < -maxOffset) {
    return -maxOffset;
  }
  return offset;
}

export function computeDoubleTapTransform(
  currentScale: number,
  tapX: number,
  tapY: number,
  viewW: number,
  viewH: number,
  targetScale: number = VIEWER_DOUBLE_TAP_SCALE
): ImageViewerTransform {
  if (currentScale > 1.1) {
    const resetResult: ImageViewerTransform = { scale: VIEWER_MIN_SCALE, offsetX: 0, offsetY: 0 };
    return resetResult;
  }
  const safeScale: number = Math.max(VIEWER_MIN_SCALE, Math.min(VIEWER_MAX_SCALE, targetScale));
  if (viewW <= 0 || viewH <= 0) {
    const centerResult: ImageViewerTransform = { scale: safeScale, offsetX: 0, offsetY: 0 };
    return centerResult;
  }
  const cx: number = viewW / 2;
  const cy: number = viewH / 2;
  const rawOffsetX: number = (cx - tapX) * (safeScale - 1);
  const rawOffsetY: number = (cy - tapY) * (safeScale - 1);
  const result: ImageViewerTransform = {
    scale: safeScale,
    offsetX: clampViewerOffset(rawOffsetX, viewW, safeScale),
    offsetY: clampViewerOffset(rawOffsetY, viewH, safeScale)
  };
  return result;
}

export function formatViewerBytesLabel(bytes: number): string {
  if (bytes <= 0) {
    return '原图';
  }
  if (bytes >= 1024 * 1024) {
    return `原图 ${(bytes / (1024 * 1024)).toFixed(1)} MB`;
  }
  return `原图 ${Math.max(1, Math.round(bytes / 1024))} KB`;
}

function detectImageExtension(buf: ArrayBuffer, urlHint: string): string {
  const view: Uint8Array = new Uint8Array(buf);
  if (view.length >= 4 && view[0] === 0x89 && view[1] === 0x50 && view[2] === 0x4E && view[3] === 0x47) {
    return 'png';
  }
  if (view.length >= 4 && view[0] === 0x47 && view[1] === 0x49 && view[2] === 0x46 && view[3] === 0x38) {
    return 'gif';
  }
  if (view.length >= 12 && view[0] === 0x52 && view[1] === 0x49 && view[2] === 0x46 && view[3] === 0x46 &&
    view[8] === 0x57 && view[9] === 0x45 && view[10] === 0x42 && view[11] === 0x50) {
    return 'webp';
  }
  if (view.length >= 2 && view[0] === 0xFF && view[1] === 0xD8) {
    return 'jpg';
  }
  const lower: string = urlHint.toLowerCase();
  if (lower.includes('.png')) {
    return 'png';
  }
  if (lower.includes('.webp')) {
    return 'webp';
  }
  if (lower.includes('.gif')) {
    return 'gif';
  }
  return 'jpg';
}

async function writeViewerTempFile(
  ctx: common.UIAbilityContext,
  buf: ArrayBuffer,
  urlHint: string,
  titleHint: string
): Promise<string> {
  const configuredDir: string = OriginalImageCache.getTempShareDir();
  const dir: string = configuredDir.length > 0 ? configuredDir : `${ctx.cacheDir}/${VIEWER_CACHE_DIR_NAME}`;
  try {
    const exists: boolean = await fileIo.access(dir);
    if (!exists) {
      await fileIo.mkdir(dir, true);
    }
    const ext: string = detectImageExtension(buf, urlHint);
    const hash: string = ResponseCacheStore.hashHex8(urlHint.length > 0 ? urlHint : titleHint);
    const targetPath: string = `${dir}/bgm_${hash}.${ext}`;
    const file: fileIo.File = await fileIo.open(
      targetPath,
      fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC | fileIo.OpenMode.WRITE_ONLY
    );
    try {
      await fileIo.write(file.fd, buf);
    } finally {
      await fileIo.close(file);
    }
    return targetPath;
  } catch (e) {
    return '';
  }
}

@ComponentV2
struct ImageViewerSlide {
  @Require @Param slideIndex: number = 0;
  @Require @Param item: ImageViewerItem = { previewUrl: '' };
  @Param originalUpgradeSeq: number = 0;
  @Param originalUpgradeIndex: number = -1;
  @Param getOriginalBytes: (idx: number) => ArrayBuffer | null = (_idx: number) => null;
  @Event onPreviewLoaded: (idx: number, bytes: ArrayBuffer, activeUrl: string, tempUri: string) => void =
    (_idx: number, _bytes: ArrayBuffer, _activeUrl: string, _tempUri: string) => {};
  @Event onCachedOriginalLoaded: (idx: number, bytes: ArrayBuffer, originalUrl: string, tempUri: string) => void =
    (_idx: number, _bytes: ArrayBuffer, _originalUrl: string, _tempUri: string) => {};
  @Event onSingleTap: () => void = () => {};
  @Event onZoomStateChange: (idx: number, zoomed: boolean) => void = (_idx: number, _zoomed: boolean) => {};

  @Local pixelMap: image.PixelMap | null = null;
  @Local isLoading: boolean = true;
  @Local errorMsg: string = '';
  @Local readyDragUri: string = '';

  @Local imgScale: number = VIEWER_MIN_SCALE;
  @Local imgOffsetX: number = 0;
  @Local imgOffsetY: number = 0;

  private viewW: number = 0;
  private viewH: number = 0;
  private pinchBaseScale: number = VIEWER_MIN_SCALE;
  private panStartX: number = 0;
  private panStartY: number = 0;
  private isAlive: boolean = true;
  private lastAppliedUpgradeSeq: number = 0;

  aboutToAppear(): void {
    this.isAlive = true;
    this.loadPreview();
  }

  aboutToDisappear(): void {
    this.isAlive = false;
    this.replacePixelMap(null);
  }

  @Monitor('originalUpgradeSeq')
  private onOriginalUpgrade(): void {
    if (this.originalUpgradeIndex !== this.slideIndex) {
      return;
    }
    if (this.originalUpgradeSeq === this.lastAppliedUpgradeSeq) {
      return;
    }
    this.lastAppliedUpgradeSeq = this.originalUpgradeSeq;
    const origBytes: ArrayBuffer | null = this.getOriginalBytes(this.slideIndex);
    if (origBytes !== null && origBytes.byteLength > 0) {
      this.applyOriginalBytes(origBytes);
    }
  }

  private replacePixelMap(next: image.PixelMap | null): void {
    const prev: image.PixelMap | null = this.pixelMap;
    this.pixelMap = next;
    if (prev !== null && prev !== next) {
      try {
        prev.release();
      } catch (e) {
        // Ignore already-released PixelMap error
      }
    }
  }

  private async prepareDragUri(bytes: ArrayBuffer, urlHint: string): Promise<string> {
    const ctx: common.UIAbilityContext | undefined =
      this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    if (ctx === undefined) {
      return '';
    }
    const tempPath: string = await writeViewerTempFile(ctx, bytes, urlHint, this.item.title ?? '');
    if (tempPath.length === 0) {
      return '';
    }
    try {
      return fileUri.getUriFromPath(tempPath);
    } catch (e) {
      return '';
    }
  }

  private async loadPreview(): Promise<void> {
    this.isLoading = true;
    this.errorMsg = '';

    // B1: probe OriginalImageCache first (memory -> disk) so reopening skips preview & network completely.
    if (hasDistinctOriginalUrl(this.item)) {
      const origUrl: string = this.item.originalUrl ?? '';
      const cachedOrig: ArrayBuffer | null = await OriginalImageCache.getCached(origUrl);
      if (!this.isAlive) {
        return;
      }
      if (cachedOrig !== null && cachedOrig.byteLength > 0) {
        const origDecoded: image.PixelMap | null = await ProxyImageLoader.decodePixelMap(cachedOrig, 0);
        if (!this.isAlive) {
          if (origDecoded !== null) {
            try {
              origDecoded.release();
            } catch (e) {
              // Ignore release failure
            }
          }
          return;
        }
        if (origDecoded !== null) {
          hilog.info(LOG_DOMAIN, LOG_TAG, 'Slide %{public}d hit cached original (%{public}d bytes)', this.slideIndex, cachedOrig.byteLength);
          this.replacePixelMap(origDecoded);
          this.isLoading = false;
          const origDragUri: string = await this.prepareDragUri(cachedOrig, origUrl);
          if (!this.isAlive) {
            return;
          }
          this.readyDragUri = origDragUri;
          this.onCachedOriginalLoaded(this.slideIndex, cachedOrig, origUrl, origDragUri);
          return;
        }
      }
    }

    const primaryUrl: string = this.item.previewUrl.length > 0
      ? this.item.previewUrl
      : (this.item.originalUrl ?? '');
    if (primaryUrl.length === 0) {
      this.errorMsg = '暂无可查看的图片地址';
      this.isLoading = false;
      return;
    }

    const bytes: ArrayBuffer | null = await ProxyImageLoader.loadRawBytes(primaryUrl);
    if (!this.isAlive) {
      return;
    }
    if (bytes === null || bytes.byteLength === 0) {
      this.errorMsg = '图片加载失败，请检查网络或代理设置';
      this.isLoading = false;
      return;
    }

    const decoded: image.PixelMap | null = await ProxyImageLoader.decodePixelMap(bytes, 0);
    if (!this.isAlive) {
      if (decoded !== null) {
        try {
          decoded.release();
        } catch (e) {
          // Ignore release failure
        }
      }
      return;
    }
    if (decoded === null) {
      this.errorMsg = '图片解码失败';
      this.isLoading = false;
      return;
    }

    this.replacePixelMap(decoded);
    this.isLoading = false;
    const dragUri: string = await this.prepareDragUri(bytes, primaryUrl);
    if (!this.isAlive) {
      return;
    }
    this.readyDragUri = dragUri;
    this.onPreviewLoaded(this.slideIndex, bytes, primaryUrl, dragUri);
  }

  private async applyOriginalBytes(bytes: ArrayBuffer): Promise<void> {
    const decoded: image.PixelMap | null = await ProxyImageLoader.decodePixelMap(bytes, 0);
    if (!this.isAlive) {
      if (decoded !== null) {
        try {
          decoded.release();
        } catch (e) {
          // Ignore release failure
        }
      }
      return;
    }
    if (decoded === null) {
      return;
    }
    this.replacePixelMap(decoded);
    this.isLoading = false;
    this.errorMsg = '';
    const dragUri: string = await this.prepareDragUri(bytes, this.item.originalUrl ?? this.item.previewUrl);
    if (this.isAlive && dragUri.length > 0) {
      this.readyDragUri = dragUri;
    }
  }

  private notifyZoomState(): void {
    this.onZoomStateChange(this.slideIndex, this.imgScale > VIEWER_ZOOM_LOCK_THRESHOLD);
  }

  private handleDoubleTap(event: GestureEvent): void {
    let tapX: number = this.viewW / 2;
    let tapY: number = this.viewH / 2;
    if (event.fingerList !== undefined && event.fingerList.length > 0) {
      tapX = event.fingerList[0].localX;
      tapY = event.fingerList[0].localY;
    }
    const next: ImageViewerTransform = computeDoubleTapTransform(
      this.imgScale,
      tapX,
      tapY,
      this.viewW,
      this.viewH,
      VIEWER_DOUBLE_TAP_SCALE
    );
    try {
      this.getUIContext().animateTo({ duration: 220, curve: Curve.EaseOut }, () => {
        this.imgScale = next.scale;
        this.imgOffsetX = next.offsetX;
        this.imgOffsetY = next.offsetY;
      });
    } catch (e) {
      this.imgScale = next.scale;
      this.imgOffsetX = next.offsetX;
      this.imgOffsetY = next.offsetY;
    }
    this.onZoomStateChange(this.slideIndex, next.scale > VIEWER_ZOOM_LOCK_THRESHOLD);
  }

  private handleDragStart(event: DragEvent): DragItemInfo {
    const info: DragItemInfo = {};
    if (this.pixelMap !== null) {
      info.pixelMap = this.pixelMap;
    }
    if (this.readyDragUri.length > 0) {
      const imgRecord: unifiedDataChannel.Image = new unifiedDataChannel.Image();
      imgRecord.imageUri = this.readyDragUri;
      const unifiedData: unifiedDataChannel.UnifiedData = new unifiedDataChannel.UnifiedData(imgRecord);
      event.setData(unifiedData);
    }
    return info;
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#000000')
        .onClick(() => {
          this.onSingleTap();
        })

      if (this.isLoading) {
        Column({ space: 12 }) {
          LoadingProgress()
            .width(36)
            .height(36)
            .color('#FFFFFF')
          Text('正在加载图片…')
            .fontSize(13)
            .fontColor('#CCFFFFFF')
        }
      } else if (this.errorMsg.length > 0 || this.pixelMap === null) {
        Column({ space: 14 }) {
          SymbolGlyph($r('sys.symbol.picture'))
            .fontSize(42)
            .fontColor(['#80FFFFFF'])
          Text(this.errorMsg.length > 0 ? this.errorMsg : '图片加载失败')
            .fontSize(14)
            .fontColor('#CCFFFFFF')
          Button('重试', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .height(38)
            .fontSize(14)
            .fontColor('#FFFFFF')
            .backgroundColor('#33FFFFFF')
            .onClick(() => {
              this.loadPreview();
            })
        }
      } else {
        Image(this.pixelMap)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Contain)
          .scale({ x: this.imgScale, y: this.imgScale })
          .translate({ x: this.imgOffsetX, y: this.imgOffsetY })
          .draggable(this.imgScale <= VIEWER_ZOOM_LOCK_THRESHOLD && this.readyDragUri.length > 0)
          .onDragStart((event: DragEvent) => {
            return this.handleDragStart(event);
          })
          .onAreaChange((_oldArea: Area, newArea: Area) => {
            this.viewW = Number(newArea.width);
            this.viewH = Number(newArea.height);
          })
          .gesture(
            GestureGroup(
              GestureMode.Exclusive,
              TapGesture({ count: 2 })
                .onAction((event: GestureEvent) => {
                  this.handleDoubleTap(event);
                }),
              TapGesture({ count: 1 })
                .onAction(() => {
                  this.onSingleTap();
                }),
              PinchGesture({ fingers: 2 })
                .onActionStart(() => {
                  this.pinchBaseScale = this.imgScale;
                })
                .onActionUpdate((event: GestureEvent) => {
                  const nextScale: number = Math.max(
                    VIEWER_MIN_SCALE,
                    Math.min(VIEWER_MAX_SCALE, this.pinchBaseScale * event.scale)
                  );
                  this.imgScale = nextScale;
                  if (nextScale <= VIEWER_ZOOM_LOCK_THRESHOLD) {
                    this.imgOffsetX = 0;
                    this.imgOffsetY = 0;
                  } else {
                    this.imgOffsetX = clampViewerOffset(this.imgOffsetX, this.viewW, nextScale);
                    this.imgOffsetY = clampViewerOffset(this.imgOffsetY, this.viewH, nextScale);
                  }
                  this.notifyZoomState();
                }),
              PanGesture({
                direction: this.imgScale > VIEWER_ZOOM_LOCK_THRESHOLD ? PanDirection.All : PanDirection.None
              })
                .onActionStart(() => {
                  this.panStartX = this.imgOffsetX;
                  this.panStartY = this.imgOffsetY;
                })
                .onActionUpdate((event: GestureEvent) => {
                  if (this.imgScale > VIEWER_ZOOM_LOCK_THRESHOLD) {
                    this.imgOffsetX = clampViewerOffset(
                      this.panStartX + event.offsetX,
                      this.viewW,
                      this.imgScale
                    );
                    this.imgOffsetY = clampViewerOffset(
                      this.panStartY + event.offsetY,
                      this.viewH,
                      this.imgScale
                    );
                  }
                })
            )
          )
      }
    }
    .width('100%')
    .height('100%')
  }
}

/**
 * Reusable full-screen image viewer supporting single and multi-image galleries.
 * Layout: top-left back, bottom-left counter + "查看原图", bottom-right Save (SaveButton) + Share (Share Kit).
 * Interactions: single-tap toggles controls, double-tap zooms at tap point, pinch 1x-4x,
 * zoomed pan, and long-press system drag-out (UDMF) at 1x.
 */
@ComponentV2
export struct ImageViewer {
  @Param images: ImageViewerItem[] = [];
  @Param initialIndex: number = 0;
  @Event onClose: () => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  @Local currentIndex: number = 0;
  @Local showControls: boolean = true;
  @Local isCurrentZoomed: boolean = false;
  @Local isBusyAction: boolean = false;

  @Local activeOriginalLoading: boolean = false;
  @Local activeOriginalLoaded: boolean = false;
  @Local activeOriginalBytes: number = 0;
  @Local activeHasDistinctOriginal: boolean = false;
  @Local activeOriginalError: boolean = false;

  @Local originalUpgradeSeq: number = 0;
  @Local originalUpgradeIndex: number = -1;

  private assetMap: Map<number, ViewerAssetEntry> = new Map<number, ViewerAssetEntry>();
  private zoomedSet: Set<number> = new Set<number>();
  private isAlive: boolean = true;

  aboutToAppear(): void {
    this.isAlive = true;
    this.currentIndex = clampViewerIndex(this.initialIndex, this.images.length);
    this.syncActiveStatus();
  }

  aboutToDisappear(): void {
    this.isAlive = false;
    this.assetMap.clear();
    this.zoomedSet.clear();
  }

  private getOrCreateEntry(idx: number): ViewerAssetEntry {
    const existing: ViewerAssetEntry | undefined = this.assetMap.get(idx);
    if (existing !== undefined) {
      return existing;
    }
    const item: ImageViewerItem | undefined = this.images[idx];
    const entry: ViewerAssetEntry = {
      previewBytes: null,
      previewUrl: item?.previewUrl ?? '',
      originalBytes: null,
      originalUrl: item?.originalUrl ?? '',
      isOriginalLoaded: false,
      isLoadingOriginal: false,
      originalError: false,
      tempUri: ''
    };
    this.assetMap.set(idx, entry);
    return entry;
  }

  private syncActiveStatus(): void {
    const item: ImageViewerItem | undefined = this.images[this.currentIndex];
    const entry: ViewerAssetEntry | undefined = this.assetMap.get(this.currentIndex);
    this.activeHasDistinctOriginal = hasDistinctOriginalUrl(item);
    this.activeOriginalLoading = entry?.isLoadingOriginal ?? false;
    this.activeOriginalLoaded = entry?.isOriginalLoaded ?? false;
    this.activeOriginalBytes = entry?.originalBytes?.byteLength ?? 0;
    this.activeOriginalError = entry?.originalError ?? false;
    this.isCurrentZoomed = this.zoomedSet.has(this.currentIndex);
  }

  private showToast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
    } catch (e) {
      // Ignore toast failure
    }
  }

  private isGlassEnabled(): boolean {
    return this.session.settings.materialStyle !== 'off';
  }

  private viewerBlurStyle(): BlurStyle {
    return this.session.settings.materialStyle === 'regular' ? BlurStyle.Regular : BlurStyle.Thin;
  }

  private viewerBlurOptions(): BackgroundBlurStyleOptions {
    const styleKey: string = this.session.settings.materialStyle;
    const scale: number = styleKey === 'ultra_thin' ? 0.65 : (styleKey === 'regular' ? 1.0 : 0.85);
    const opts: BackgroundBlurStyleOptions = {
      colorMode: ThemeColorMode.DARK,
      adaptiveColor: AdaptiveColor.AVERAGE,
      scale: scale,
      policy: BlurStyleActivePolicy.ALWAYS_ACTIVE
    };
    return opts;
  }

  private glassFillColor(): string {
    const styleKey: string = this.session.settings.materialStyle;
    if (styleKey === 'ultra_thin') {
      return '#2E202024';
    }
    if (styleKey === 'regular') {
      return '#521E1E22';
    }
    return '#3D202024';
  }

  private glassRimColor(): string {
    return '#47FFFFFF';
  }

  private handlePreviewLoaded(idx: number, bytes: ArrayBuffer, activeUrl: string, tempUri: string): void {
    const entry: ViewerAssetEntry = this.getOrCreateEntry(idx);
    entry.previewBytes = bytes;
    entry.previewUrl = activeUrl;
    if (tempUri.length > 0 && !entry.isOriginalLoaded) {
      entry.tempUri = tempUri;
    }
    if (idx === this.currentIndex) {
      this.syncActiveStatus();
    }
  }

  private handleCachedOriginalLoaded(idx: number, bytes: ArrayBuffer, originalUrl: string, tempUri: string): void {
    const entry: ViewerAssetEntry = this.getOrCreateEntry(idx);
    entry.originalBytes = bytes;
    entry.originalUrl = originalUrl;
    entry.isOriginalLoaded = true;
    entry.isLoadingOriginal = false;
    entry.originalError = false;
    if (tempUri.length > 0) {
      entry.tempUri = tempUri;
    }
    if (idx === this.currentIndex) {
      this.syncActiveStatus();
    }
  }

  private handleZoomStateChange(idx: number, zoomed: boolean): void {
    if (zoomed) {
      this.zoomedSet.add(idx);
    } else {
      this.zoomedSet.delete(idx);
    }
    if (idx === this.currentIndex) {
      this.isCurrentZoomed = zoomed;
    }
  }

  private handlePageChanged(idx: number): void {
    this.currentIndex = clampViewerIndex(idx, this.images.length);
    this.syncActiveStatus();
  }

  private getOriginalBytesForSlide(idx: number): ArrayBuffer | null {
    return this.assetMap.get(idx)?.originalBytes ?? null;
  }

  private async loadOriginalForIndex(idx: number, notifySuccess: boolean): Promise<boolean> {
    const item: ImageViewerItem | undefined = this.images[idx];
    if (!hasDistinctOriginalUrl(item)) {
      return false;
    }
    const entry: ViewerAssetEntry = this.getOrCreateEntry(idx);
    if (entry.isOriginalLoaded && entry.originalBytes !== null) {
      return true;
    }
    if (entry.isLoadingOriginal) {
      return false;
    }
    const targetUrl: string = item?.originalUrl ?? '';
    entry.isLoadingOriginal = true;
    entry.originalError = false;
    if (idx === this.currentIndex) {
      this.syncActiveStatus();
    }

    const bytes: ArrayBuffer | null = await OriginalImageCache.load(targetUrl);
    if (!this.isAlive) {
      return false;
    }
    entry.isLoadingOriginal = false;
    if (bytes === null || bytes.byteLength === 0) {
      entry.originalError = true;
      if (idx === this.currentIndex) {
        this.syncActiveStatus();
      }
      if (notifySuccess) {
        this.showToast('原图加载失败，请重试');
      }
      return false;
    }

    entry.originalBytes = bytes;
    entry.originalUrl = targetUrl;
    entry.isOriginalLoaded = true;
    entry.originalError = false;
    this.originalUpgradeIndex = idx;
    this.originalUpgradeSeq = this.originalUpgradeSeq + 1;
    if (idx === this.currentIndex) {
      this.syncActiveStatus();
    }
    return true;
  }

  private async awaitOriginalWithTimeout(idx: number, timeoutMs: number): Promise<ArrayBuffer | null> {
    let timerId: number = -1;
    const timeoutPromise: Promise<boolean> = new Promise<boolean>((resolve: (value: boolean) => void) => {
      timerId = setTimeout(() => {
        timerId = -1;
        resolve(false);
      }, timeoutMs);
    });
    const fetchPromise: Promise<boolean> = this.loadOriginalForIndex(idx, false);
    let ok: boolean = false;
    try {
      ok = await Promise.race<boolean>([fetchPromise, timeoutPromise]);
    } finally {
      if (timerId >= 0) {
        clearTimeout(timerId);
        timerId = -1;
      }
    }
    if (ok) {
      const refreshed: ViewerAssetEntry | undefined = this.assetMap.get(idx);
      if (refreshed?.originalBytes !== null && refreshed?.originalBytes !== undefined) {
        return refreshed.originalBytes;
      }
    }
    return null;
  }

  private async resolveActionBytes(idx: number, timeoutMs: number = VIEWER_ACTION_ORIGINAL_TIMEOUT_MS): Promise<ArrayBuffer | null> {
    const item: ImageViewerItem | undefined = this.images[idx];
    const entry: ViewerAssetEntry | undefined = this.assetMap.get(idx);
    if (hasDistinctOriginalUrl(item)) {
      if (entry !== undefined && entry.isOriginalLoaded && entry.originalBytes !== null) {
        return entry.originalBytes;
      }
      this.showToast('正在获取原图…');
      const originalBytes: ArrayBuffer | null = await this.awaitOriginalWithTimeout(idx, timeoutMs);
      if (originalBytes !== null) {
        return originalBytes;
      }
    }
    return this.assetMap.get(idx)?.previewBytes ?? null;
  }

  private resolveActionUrl(idx: number): string {
    const entry: ViewerAssetEntry | undefined = this.assetMap.get(idx);
    if (entry !== undefined && entry.isOriginalLoaded && entry.originalUrl.length > 0) {
      return entry.originalUrl;
    }
    if (entry !== undefined && entry.previewUrl.length > 0) {
      return entry.previewUrl;
    }
    return this.images[idx]?.previewUrl ?? '';
  }

  private handleSaveButtonClick(result: SaveButtonOnClickResult, error?: BusinessError<void>): void {
    if (result === SaveButtonOnClickResult.CANCELED_BY_USER) {
      this.showToast('已取消保存');
      return;
    }
    if (result !== SaveButtonOnClickResult.SUCCESS) {
      const detail: string = error?.message ?? '授权失败';
      this.showToast(`保存失败：${detail}`);
      return;
    }
    this.saveCurrentImage();
  }

  private async saveCurrentImage(): Promise<void> {
    if (this.isBusyAction) {
      return;
    }
    const ctx: common.UIAbilityContext | undefined =
      this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    if (ctx === undefined) {
      this.showToast('保存失败：上下文不可用');
      return;
    }
    const targetIdx: number = this.currentIndex;
    this.isBusyAction = true;
    try {
      const bytes: ArrayBuffer | null = await this.resolveActionBytes(targetIdx);
      if (!this.isAlive) {
        return;
      }
      if (bytes === null || bytes.byteLength === 0) {
        this.showToast('图片尚未加载完成');
        return;
      }
      const urlHint: string = this.resolveActionUrl(targetIdx);
      const ext: string = detectImageExtension(bytes, urlHint);
      const titleHint: string = this.images[targetIdx]?.title ?? 'image';
      const hash: string = ResponseCacheStore.hashHex8(urlHint.length > 0 ? urlHint : titleHint);
      const createOpts: photoAccessHelper.CreateOptions = {
        title: `bgm_${hash}_${Date.now()}`
      };
      const helper: photoAccessHelper.PhotoAccessHelper = photoAccessHelper.getPhotoAccessHelper(ctx);
      try {
        const changeRequest: photoAccessHelper.MediaAssetChangeRequest =
          photoAccessHelper.MediaAssetChangeRequest.createAssetRequest(
            ctx,
            photoAccessHelper.PhotoType.IMAGE,
            ext,
            createOpts
          );
        changeRequest.addResource(photoAccessHelper.ResourceType.IMAGE_RESOURCE, bytes);
        await helper.applyChanges(changeRequest);
      } finally {
        try {
          helper.release().catch(() => {
            // Ignore PhotoAccessHelper release failure
          });
        } catch (releaseErr) {
          // Ignore synchronous release failure
        }
      }
      this.showToast('已保存到相册');
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      this.showToast(`保存失败：${err.message ?? '未知错误'}`);
    } finally {
      this.isBusyAction = false;
    }
  }

  private async handleShareCurrentImage(): Promise<void> {
    if (this.isBusyAction) {
      return;
    }
    const ctx: common.UIAbilityContext | undefined =
      this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    if (ctx === undefined) {
      this.showToast('分享失败：上下文不可用');
      return;
    }
    const targetIdx: number = this.currentIndex;
    this.isBusyAction = true;
    try {
      const bytes: ArrayBuffer | null = await this.resolveActionBytes(targetIdx);
      if (!this.isAlive) {
        return;
      }
      if (bytes === null || bytes.byteLength === 0) {
        this.showToast('图片尚未加载完成');
        return;
      }
      const urlHint: string = this.resolveActionUrl(targetIdx);
      const titleHint: string = this.images[targetIdx]?.title ?? 'Bangumi 图片';
      const tempPath: string = await writeViewerTempFile(ctx, bytes, urlHint, titleHint);
      if (tempPath.length === 0) {
        this.showToast('分享失败：无法写入临时文件');
        return;
      }
      const ext: string = detectImageExtension(bytes, urlHint);
      const uri: string = fileUri.getUriFromPath(tempPath);
      let utd: string = uniformTypeDescriptor.UniformDataType.JPEG;
      try {
        const resolved: string = uniformTypeDescriptor.getUniformDataTypeByFilenameExtension(`.${ext}`);
        if (resolved.length > 0) {
          utd = resolved;
        }
      } catch (e) {
        utd = uniformTypeDescriptor.UniformDataType.JPEG;
      }
      const sharedData: systemShare.SharedData = new systemShare.SharedData({
        utd: utd,
        uri: uri,
        title: titleHint.length > 0 ? titleHint : 'Bangumi 图片'
      });
      const controller: systemShare.ShareController = new systemShare.ShareController(sharedData);
      await controller.show(ctx, {
        selectionMode: systemShare.SelectionMode.SINGLE,
        previewMode: systemShare.SharePreviewMode.DETAIL
      });
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      this.showToast(`分享失败：${err.message ?? '当前设备暂不支持'}`);
    } finally {
      this.isBusyAction = false;
    }
  }

  private originalButtonText(): string {
    if (this.activeOriginalLoading) {
      return '加载中';
    }
    if (this.activeOriginalLoaded) {
      return formatViewerBytesLabel(this.activeOriginalBytes);
    }
    if (this.activeOriginalError) {
      return '重试原图';
    }
    if (!this.activeHasDistinctOriginal) {
      return '原图';
    }
    return '查看原图';
  }

  private topControlPadding(): number {
    return Math.max(16, this.session.topAvoidHeight + 8);
  }

  private bottomControlPadding(): number {
    return Math.max(18, this.session.bottomAvoidHeight + 12);
  }

  private leftControlPadding(): number {
    return Math.max(16, this.session.leftAvoidWidth + 12);
  }

  private rightControlPadding(): number {
    return Math.max(16, this.session.rightAvoidWidth + 12);
  }

  @Builder
  private buildBackButton() {
    if (this.isGlassEnabled()) {
      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor(['#FFFFFF'])
      }
      .width(42)
      .height(42)
      .backgroundColor(this.glassFillColor())
      .backgroundBlurStyle(this.viewerBlurStyle(), this.viewerBlurOptions())
      .border({ width: 0.6, color: this.glassRimColor() })
      .shadow({ radius: 10, color: '#33000000', offsetX: 0, offsetY: 2 })
      .onClick(() => {
        this.onClose();
      })
    } else {
      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor(['#FFFFFF'])
      }
      .width(42)
      .height(42)
      .backgroundColor('#6618181A')
      .border({ width: 0.5, color: '#2EFFFFFF' })
      .onClick(() => {
        this.onClose();
      })
    }
  }

  @Builder
  private buildCounterPill() {
    if (this.isGlassEnabled()) {
      Row() {
        Text(formatViewerCounter(this.currentIndex, this.images.length))
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
      }
      .height(36)
      .padding({ left: 12, right: 12 })
      .borderRadius(18)
      .backgroundColor(this.glassFillColor())
      .backgroundBlurStyle(this.viewerBlurStyle(), this.viewerBlurOptions())
      .border({ width: 0.6, color: this.glassRimColor() })
      .shadow({ radius: 10, color: '#33000000', offsetX: 0, offsetY: 2 })
      .alignItems(VerticalAlign.Center)
    } else {
      Row() {
        Text(formatViewerCounter(this.currentIndex, this.images.length))
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
      }
      .height(36)
      .padding({ left: 12, right: 12 })
      .borderRadius(18)
      .backgroundColor('#6618181A')
      .border({ width: 0.5, color: '#2EFFFFFF' })
      .alignItems(VerticalAlign.Center)
    }
  }

  @Builder
  private buildOriginalPill() {
    if (this.activeHasDistinctOriginal && !this.activeOriginalLoaded) {
      if (this.isGlassEnabled()) {
        Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
          Row({ space: 6 }) {
            if (this.activeOriginalLoading) {
              LoadingProgress()
                .width(14)
                .height(14)
                .color('#FFFFFF')
            }
            Text(this.originalButtonText())
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
          }
        }
        .height(36)
        .padding({ left: 14, right: 14 })
        .backgroundColor(this.glassFillColor())
        .backgroundBlurStyle(this.viewerBlurStyle(), this.viewerBlurOptions())
        .border({ width: 0.6, color: this.glassRimColor() })
        .shadow({ radius: 10, color: '#33000000', offsetX: 0, offsetY: 2 })
        .enabled(!this.activeOriginalLoading)
        .onClick(() => {
          this.loadOriginalForIndex(this.currentIndex, true);
        })
      } else {
        Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
          Row({ space: 6 }) {
            if (this.activeOriginalLoading) {
              LoadingProgress()
                .width(14)
                .height(14)
                .color('#FFFFFF')
            }
            Text(this.originalButtonText())
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
          }
        }
        .height(36)
        .padding({ left: 14, right: 14 })
        .backgroundColor('#6618181A')
        .border({ width: 0.5, color: '#2EFFFFFF' })
        .enabled(!this.activeOriginalLoading)
        .onClick(() => {
          this.loadOriginalForIndex(this.currentIndex, true);
        })
      }
    } else if (this.isGlassEnabled()) {
      // Render loaded/static original badge as a regular Row so it never gets disabled opacity wash-out.
      Row() {
        Text(this.originalButtonText())
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor('#F0FFFFFF')
      }
      .height(36)
      .padding({ left: 14, right: 14 })
      .borderRadius(18)
      .backgroundColor(this.glassFillColor())
      .backgroundBlurStyle(this.viewerBlurStyle(), this.viewerBlurOptions())
      .border({ width: 0.6, color: this.glassRimColor() })
      .shadow({ radius: 10, color: '#33000000', offsetX: 0, offsetY: 2 })
      .alignItems(VerticalAlign.Center)
    } else {
      Row() {
        Text(this.originalButtonText())
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor('#F0FFFFFF')
      }
      .height(36)
      .padding({ left: 14, right: 14 })
      .borderRadius(18)
      .backgroundColor('#6618181A')
      .border({ width: 0.5, color: '#2EFFFFFF' })
      .alignItems(VerticalAlign.Center)
    }
  }

  @Builder
  private buildSaveCircleButton() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.isGlassEnabled()) {
        // Real-time frosted glass backdrop behind security SaveButton (alpha=0x1A minimum on top layer).
        Row()
          .width(42)
          .height(42)
          .borderRadius(21)
          .backgroundColor(this.glassFillColor())
          .backgroundBlurStyle(this.viewerBlurStyle(), this.viewerBlurOptions())
          .border({ width: 0.6, color: this.glassRimColor() })
          .shadow({ radius: 10, color: '#33000000', offsetX: 0, offsetY: 2 })
          .hitTestBehavior(HitTestMode.None)

        SaveButton({
          icon: SaveIconStyle.LINES,
          buttonType: ButtonType.Circle
        })
          .width(42)
          .height(42)
          .iconSize(20)
          .iconColor('#FFFFFF')
          .backgroundColor('#1A000000')
          .enabled(!this.isBusyAction)
          .userCancelEvent(true)
          .onClick((_event: ClickEvent, result: SaveButtonOnClickResult, error?: BusinessError<void>) => {
            this.handleSaveButtonClick(result, error);
          })
      } else {
        SaveButton({
          icon: SaveIconStyle.LINES,
          buttonType: ButtonType.Circle
        })
          .width(42)
          .height(42)
          .iconSize(20)
          .iconColor('#FFFFFF')
          .backgroundColor('#6618181A')
          .borderWidth(0.5)
          .borderColor('#2EFFFFFF')
          .enabled(!this.isBusyAction)
          .userCancelEvent(true)
          .onClick((_event: ClickEvent, result: SaveButtonOnClickResult, error?: BusinessError<void>) => {
            this.handleSaveButtonClick(result, error);
          })
      }
    }
    .width(42)
    .height(42)
  }

  @Builder
  private buildShareCircleButton() {
    if (this.isGlassEnabled()) {
      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        SymbolGlyph($r('sys.symbol.share'))
          .fontSize(19)
          .fontColor(['#FFFFFF'])
      }
      .width(42)
      .height(42)
      .backgroundColor(this.glassFillColor())
      .backgroundBlurStyle(this.viewerBlurStyle(), this.viewerBlurOptions())
      .border({ width: 0.6, color: this.glassRimColor() })
      .shadow({ radius: 10, color: '#33000000', offsetX: 0, offsetY: 2 })
      .enabled(!this.isBusyAction)
      .onClick(() => {
        this.handleShareCurrentImage();
      })
    } else {
      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        SymbolGlyph($r('sys.symbol.share'))
          .fontSize(19)
          .fontColor(['#FFFFFF'])
      }
      .width(42)
      .height(42)
      .backgroundColor('#6618181A')
      .border({ width: 0.5, color: '#2EFFFFFF' })
      .enabled(!this.isBusyAction)
      .onClick(() => {
        this.handleShareCurrentImage();
      })
    }
  }

  @Builder
  private buildControlsOverlay() {
    // Top-left back button
    Row() {
      this.buildBackButton()
    }
    .width('100%')
    .padding({ left: this.leftControlPadding(), top: this.topControlPadding() })
    .position({ x: 0, y: 0 })
    .hitTestBehavior(HitTestMode.Transparent)

    // Bottom bar: left (counter + original), right (Save + Share)
    Row() {
      Row({ space: 8 }) {
        this.buildCounterPill()
        this.buildOriginalPill()
      }
      .alignItems(VerticalAlign.Center)

      Blank()

      Row({ space: 10 }) {
        this.buildSaveCircleButton()
        this.buildShareCircleButton()
      }
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding({
      left: this.leftControlPadding(),
      right: this.rightControlPadding(),
      bottom: this.bottomControlPadding()
    })
    .alignItems(VerticalAlign.Center)
    .alignSelf(ItemAlign.End)
    .hitTestBehavior(HitTestMode.Transparent)
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      if (this.images.length === 0) {
        Column() {
          Text('暂无图片')
            .fontSize(14)
            .fontColor('#CCFFFFFF')
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#000000')
        .onClick(() => {
          this.showControls = !this.showControls;
        })
      } else {
        Swiper() {
          ForEach(
            this.images,
            (item: ImageViewerItem, idx: number) => {
              ImageViewerSlide({
                slideIndex: idx,
                item: item,
                originalUpgradeSeq: this.originalUpgradeSeq,
                originalUpgradeIndex: this.originalUpgradeIndex,
                getOriginalBytes: (targetIdx: number): ArrayBuffer | null => this.getOriginalBytesForSlide(targetIdx),
                onPreviewLoaded: (loadedIdx: number, bytes: ArrayBuffer, activeUrl: string, tempUri: string) => {
                  this.handlePreviewLoaded(loadedIdx, bytes, activeUrl, tempUri);
                },
                onCachedOriginalLoaded: (loadedIdx: number, bytes: ArrayBuffer, origUrl: string, tempUri: string) => {
                  this.handleCachedOriginalLoaded(loadedIdx, bytes, origUrl, tempUri);
                },
                onSingleTap: () => {
                  this.showControls = !this.showControls;
                },
                onZoomStateChange: (zoomIdx: number, zoomed: boolean) => {
                  this.handleZoomStateChange(zoomIdx, zoomed);
                }
              })
            },
            (item: ImageViewerItem, idx: number) => `${idx}_${item.previewUrl}_${item.originalUrl ?? ''}`
          )
        }
        .width('100%')
        .height('100%')
        .index(this.currentIndex)
        .loop(false)
        .indicator(false)
        .disableSwipe(this.isCurrentZoomed || this.images.length <= 1)
        .onChange((idx: number) => {
          this.handlePageChanged(idx);
        })
      }

      if (this.showControls) {
        this.buildControlsOverlay()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#000000')
  }
}
