import { AbilityConstant, bundleManager, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { display, window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { HttpClient } from '../utils/HttpClient';
import { LocalDatabase } from '../utils/LocalDatabase';
import { OriginalImageCache } from '../utils/OriginalImageCache';
import { PreferencesStore } from '../utils/PreferencesStore';
import { ProxyImageLoader } from '../utils/ProxyImageLoader';
import { ResponseCacheStore } from '../utils/ResponseCacheStore';
import { AppSessionStore } from '../viewmodel/AppSessionStore';

const LOG_DOMAIN: number = 0x0B60;
const LOG_TAG: string = 'BgmEntryAbility';

export default class EntryAbility extends UIAbility {
  private mainWindow: window.Window | null = null;
  private avoidAreaCallback: ((data: window.AvoidAreaOptions) => void) | null = null;
  private windowSizeCallback: ((size: window.Size) => void) | null = null;
  private displayChangeCallback: ((displayId: number) => void) | null = null;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onCreate');
    try {
      const bundleInfo: bundleManager.BundleInfo = bundleManager.getBundleInfoForSelfSync(
        bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT
      );
      if (bundleInfo.versionName.length > 0) {
        HttpClient.setUserAgentVersion(bundleInfo.versionName);
      }
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'getBundleInfoForSelfSync failed: %{public}s', err.message ?? '');
    }
    const session: AppSessionStore = AppSessionStore.getInstance();
    session.updateSystemColorMode(this.context.config.colorMode);
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'setColorMode failed: %{public}s', err.message ?? '');
    }
    // Set cache directories synchronously, then initialize Preferences, RelationalStore, and disk caches asynchronously.
    ResponseCacheStore.init(this.context.cacheDir, this.context.filesDir);
    ProxyImageLoader.init(this.context.cacheDir);
    OriginalImageCache.init(this.context.cacheDir);
    PreferencesStore.init(this.context).then(async () => {
      session.restoreFromStorage();
      session.attachAbility(this.context, this.mainWindow);
      await LocalDatabase.init(this.context);
      if (LocalDatabase.hasMigratedLegacyData()) {
        session.notifyProgressChanged();
        session.settingsVersion = session.settingsVersion + 1;
      }
    });
  }

  onBackground(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onBackground');
    ResponseCacheStore.flush().finally(() => {
      ResponseCacheStore.clearMemoryCache();
    });
    ProxyImageLoader.releaseMemoryCache();
    OriginalImageCache.releaseMemoryCache();
    OriginalImageCache.runEvictionAsync(false).catch(() => {
      // Ignore background eviction error
    });
  }

  onMemoryLevel(level: AbilityConstant.MemoryLevel): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onMemoryLevel: %{public}d', level);
    if (
      level === AbilityConstant.MemoryLevel.MEMORY_LEVEL_LOW ||
      level === AbilityConstant.MemoryLevel.MEMORY_LEVEL_CRITICAL ||
      level === AbilityConstant.MemoryLevel.MEMORY_LEVEL_BACKGROUND_LOW ||
      level === AbilityConstant.MemoryLevel.MEMORY_LEVEL_BACKGROUND_CRITICAL
    ) {
      ResponseCacheStore.clearMemoryCache();
      ProxyImageLoader.releaseMemoryCache();
      OriginalImageCache.releaseMemoryCache();
    }
    if (
      level === AbilityConstant.MemoryLevel.MEMORY_LEVEL_CRITICAL ||
      level === AbilityConstant.MemoryLevel.MEMORY_LEVEL_BACKGROUND_CRITICAL
    ) {
      ResponseCacheStore.scheduleDeferredEviction(100);
      ProxyImageLoader.scheduleDeferredEviction(200);
      OriginalImageCache.runEvictionAsync(true).catch(() => {
        // Ignore critical eviction error
      });
    }
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    AppSessionStore.getInstance().updateSystemColorMode(newConfig.colorMode);
  }

  onDestroy(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onDestroy');
    OriginalImageCache.releaseMemoryCache();
    OriginalImageCache.runEvictionAsync(false).catch(() => {
      // Ignore destroy eviction error
    });
    this.cleanupWindowListeners();
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onWindowStageCreate');
    windowStage.loadContent('pages/Index', (err: BusinessError) => {
      if (err.code) {
        hilog.error(LOG_DOMAIN, LOG_TAG, 'Failed to load Index: %{public}s', JSON.stringify(err));
        return;
      }
      this.setupImmersiveWindow(windowStage);
      AppSessionStore.getInstance().applyDefaultTheme();
    });
  }

  private setupImmersiveWindow(windowStage: window.WindowStage): void {
    try {
      this.cleanupWindowListeners();
      const win: window.Window = windowStage.getMainWindowSync();
      this.mainWindow = win;
      AppSessionStore.getInstance().attachWindow(win);
      // Full-screen immersive layout: extend content into status bar & navigation bar without hiding avoid areas
      win.setWindowLayoutFullScreen(true).then(() => {
        this.syncAvoidArea(win);
        this.syncWindowSize(win);
        AppSessionStore.getInstance().syncSystemBarColor();
      }).catch((error: BusinessError) => {
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'setWindowLayoutFullScreen failed: %{public}s', error.message ?? '');
      });

      this.avoidAreaCallback = (data: window.AvoidAreaOptions) => {
        if (data.type === window.AvoidAreaType.TYPE_SYSTEM ||
          data.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR ||
          data.type === window.AvoidAreaType.TYPE_CUTOUT) {
          this.syncAvoidArea(win);
        }
      };
      win.on('avoidAreaChange', this.avoidAreaCallback);

      this.windowSizeCallback = (size: window.Size) => {
        this.updateWindowSizeFromPx(win, size.width, size.height);
        this.syncAvoidArea(win);
      };
      win.on('windowSizeChange', this.windowSizeCallback);

      this.displayChangeCallback = (_displayId: number) => {
        if (this.mainWindow !== null) {
          this.syncWindowSize(this.mainWindow);
          this.syncAvoidArea(this.mainWindow);
        }
      };
      try {
        display.on('change', this.displayChangeCallback);
      } catch (error) {
        const err: BusinessError = error as BusinessError;
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'display.on change failed: %{public}s', err.message ?? '');
      }
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.error(LOG_DOMAIN, LOG_TAG, 'setupImmersiveWindow error: %{public}s', err.message ?? '');
    }
  }

  private syncWindowSize(win: window.Window): void {
    try {
      const props: window.WindowProperties = win.getWindowProperties();
      this.updateWindowSizeFromPx(win, props.windowRect.width, props.windowRect.height);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'syncWindowSize error: %{public}s', err.message ?? '');
    }
  }

  private updateWindowSizeFromPx(win: window.Window, widthPx: number, heightPx: number): void {
    try {
      const uiCtx = win.getUIContext();
      const widthVp: number = uiCtx.px2vp(widthPx);
      const heightVp: number = uiCtx.px2vp(heightPx);
      const session: AppSessionStore = AppSessionStore.getInstance();
      session.updateWindowSize(widthVp, heightVp);
      hilog.info(
        LOG_DOMAIN,
        LOG_TAG,
        'windowSize %{public}dx%{public}dpx -> %{public}dx%{public}dvp bp=%{public}s hBp=%{public}s',
        widthPx,
        heightPx,
        Math.round(widthVp),
        Math.round(heightVp),
        session.windowBreakpoint,
        session.heightBreakpoint
      );
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'updateWindowSizeFromPx error: %{public}s', err.message ?? '');
    }
  }

  private syncAvoidArea(win: window.Window): void {
    try {
      const uiCtx = win.getUIContext();
      const props: window.WindowProperties = win.getWindowProperties();
      const winRect: window.Rect = props.windowRect;
      const sysArea: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const navArea: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const cutoutArea: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_CUTOUT);

      const topSysVp: number = uiCtx.px2vp(sysArea.topRect.height);
      const topCutoutPx: number = AppSessionStore.computeCutoutEdgeInsetPx(
        cutoutArea.topRect.top,
        cutoutArea.topRect.height,
        winRect.height,
        false
      );
      const topCutoutVp: number = topCutoutPx > 0 ? uiCtx.px2vp(topCutoutPx) : 0;
      const topVp: number = Math.max(topSysVp, topCutoutVp);

      const bottomVp: number = uiCtx.px2vp(navArea.bottomRect.height);

      const leftCutoutPx: number = AppSessionStore.computeCutoutEdgeInsetPx(
        cutoutArea.leftRect.left,
        cutoutArea.leftRect.width,
        winRect.width,
        false
      );
      const leftVp: number = leftCutoutPx > 0 ? uiCtx.px2vp(leftCutoutPx) : 0;

      const rightCutoutPx: number = AppSessionStore.computeCutoutEdgeInsetPx(
        cutoutArea.rightRect.left,
        cutoutArea.rightRect.width,
        winRect.width,
        true
      );
      const rightVp: number = rightCutoutPx > 0 ? uiCtx.px2vp(rightCutoutPx) : 0;

      AppSessionStore.getInstance().updateAvoidAreas(topVp, bottomVp, leftVp, rightVp);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'syncAvoidArea error: %{public}s', err.message ?? '');
    }
  }

  private cleanupWindowListeners(): void {
    if (this.mainWindow !== null && this.avoidAreaCallback !== null) {
      try {
        this.mainWindow.off('avoidAreaChange', this.avoidAreaCallback);
      } catch (error) {
        const err: BusinessError = error as BusinessError;
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'off avoidAreaChange failed: %{public}s', err.message ?? '');
      }
    }
    if (this.mainWindow !== null && this.windowSizeCallback !== null) {
      try {
        this.mainWindow.off('windowSizeChange', this.windowSizeCallback);
      } catch (error) {
        const err: BusinessError = error as BusinessError;
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'off windowSizeChange failed: %{public}s', err.message ?? '');
      }
    }
    if (this.displayChangeCallback !== null) {
      try {
        display.off('change', this.displayChangeCallback);
      } catch (error) {
        const err: BusinessError = error as BusinessError;
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'display.off change failed: %{public}s', err.message ?? '');
      }
    }
    this.avoidAreaCallback = null;
    this.windowSizeCallback = null;
    this.displayChangeCallback = null;
    this.mainWindow = null;
  }

  onWindowStageDestroy(): void {
    this.cleanupWindowListeners();
  }
}