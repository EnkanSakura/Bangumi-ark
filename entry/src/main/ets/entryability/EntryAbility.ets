import { AbilityConstant, bundleManager, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { HttpClient } from '../utils/HttpClient';
import { PreferencesStore } from '../utils/PreferencesStore';
import { ResponseCacheStore } from '../utils/ResponseCacheStore';
import { AppSessionStore } from '../viewmodel/AppSessionStore';

const LOG_DOMAIN: number = 0x0B60;
const LOG_TAG: string = 'BgmEntryAbility';

export default class EntryAbility extends UIAbility {
  private mainWindow: window.Window | null = null;
  private avoidAreaCallback: ((data: window.AvoidAreaOptions) => void) | null = null;
  private windowSizeCallback: ((size: window.Size) => void) | null = null;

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
    ResponseCacheStore.init(this.context.filesDir);
    PreferencesStore.init(this.context).then(() => {
      session.restoreFromStorage();
      session.attachAbility(this.context, this.mainWindow);
    });
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    AppSessionStore.getInstance().updateSystemColorMode(newConfig.colorMode);
  }

  onDestroy(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onDestroy');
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
          data.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR) {
          this.syncAvoidArea(win);
        }
      };
      win.on('avoidAreaChange', this.avoidAreaCallback);

      this.windowSizeCallback = (size: window.Size) => {
        this.updateWidthFromPx(win, size.width);
        this.syncAvoidArea(win);
      };
      win.on('windowSizeChange', this.windowSizeCallback);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.error(LOG_DOMAIN, LOG_TAG, 'setupImmersiveWindow error: %{public}s', err.message ?? '');
    }
  }

  private syncWindowSize(win: window.Window): void {
    try {
      const props: window.WindowProperties = win.getWindowProperties();
      this.updateWidthFromPx(win, props.windowRect.width);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'syncWindowSize error: %{public}s', err.message ?? '');
    }
  }

  private updateWidthFromPx(win: window.Window, widthPx: number): void {
    try {
      const uiCtx = win.getUIContext();
      const widthVp: number = uiCtx.px2vp(widthPx);
      AppSessionStore.getInstance().updateWindowWidth(widthVp);
      hilog.info(LOG_DOMAIN, LOG_TAG, 'windowSize widthPx=%{public}d widthVp=%{public}d bp=%{public}s',
        widthPx, Math.round(widthVp), AppSessionStore.getInstance().breakpoint);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'updateWidthFromPx error: %{public}s', err.message ?? '');
    }
  }

  private syncAvoidArea(win: window.Window): void {
    try {
      const uiCtx = win.getUIContext();
      const sysArea: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const navArea: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const topVp: number = uiCtx.px2vp(sysArea.topRect.height);
      const bottomVp: number = uiCtx.px2vp(navArea.bottomRect.height);
      AppSessionStore.getInstance().updateAvoidHeights(topVp, bottomVp);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'syncAvoidArea error: %{public}s', err.message ?? '');
    }
  }

  onWindowStageDestroy(): void {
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
    this.avoidAreaCallback = null;
    this.windowSizeCallback = null;
    this.mainWindow = null;
  }
}