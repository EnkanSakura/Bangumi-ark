import { LengthMetrics, uiMaterial } from '@kit.ArkUI';
import {
  hdsMaterial,
  ScrollEffectType,
  SystemMaterialParams,
  TitleBarStyleOptions
} from '@kit.UIDesignKit';
import { vibrator } from '@kit.SensorServiceKit';
import { connection } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const LOG_DOMAIN: number = 0x0B60;
const LOG_TAG: string = 'BgmImmersive';

export class ScrollHideDetector {
  private accumDown: number = 0;
  private accumUp: number = 0;

  onDidScroll(scrollOffset: number, currentYOffset: number, onToggleHidden: (hidden: boolean) => void): void {
    if (currentYOffset <= 4) {
      this.accumDown = 0;
      this.accumUp = 0;
      onToggleHidden(false);
      return;
    }
    if (scrollOffset > 0.2) {
      this.accumDown = this.accumDown + scrollOffset;
      this.accumUp = 0;
      if (this.accumDown >= 6) {
        onToggleHidden(true);
      }
    } else if (scrollOffset < -0.2) {
      this.accumUp = this.accumUp + (-scrollOffset);
      this.accumDown = 0;
      if (this.accumUp >= 4) {
        onToggleHidden(false);
      }
    }
  }

  reset(): void {
    this.accumDown = 0;
    this.accumUp = 0;
  }
}

export class ImmersiveHelper {
  private static supportedCached: boolean | null = null;

  static isImmersiveSupported(): boolean {
    if (ImmersiveHelper.supportedCached !== null) {
      return ImmersiveHelper.supportedCached;
    }
    try {
      ImmersiveHelper.supportedCached = uiMaterial.isImmersiveMaterialSupported();
    } catch (e) {
      ImmersiveHelper.supportedCached = false;
    }
    return ImmersiveHelper.supportedCached;
  }

  private static resolveStyle(styleKey: string): uiMaterial.ImmersiveStyle {
    if (styleKey === 'ultra_thin') {
      return uiMaterial.ImmersiveStyle.ULTRA_THIN;
    }
    if (styleKey === 'regular') {
      return uiMaterial.ImmersiveStyle.REGULAR;
    }
    return uiMaterial.ImmersiveStyle.THIN;
  }

  /**
   * Build immersive material for TitleBar-coupled controls (e.g. Search, ChipGroupV2 inside titleBar bottomBuilder).
   * Per HarmonyOS API 26 docs, immersive material for controls applies inside Navigation/NavDestination titleBar or bottom TabBar.
   */
  static buildTitleBarControlMaterial(
    styleKey: string,
    interactive: boolean = true,
    tintColor?: ResourceColor
  ): uiMaterial.Material | undefined {
    if (styleKey === 'off') {
      try {
        return uiMaterial.Material.empty;
      } catch (e) {
        return undefined;
      }
    }
    try {
      const opts: uiMaterial.ImmersiveOptions = {
        style: styleKey === 'regular' ? uiMaterial.ImmersiveStyle.THIN : uiMaterial.ImmersiveStyle.ULTRA_THIN,
        applyShadow: true,
        interactive: interactive,
        lightEffect: {}
      };
      if (tintColor !== undefined) {
        opts.materialColor = tintColor;
      }
      return new uiMaterial.ImmersiveMaterial(opts);
    } catch (e) {
      return undefined;
    }
  }

  /**
   * Build official ULTRA_THICK immersive material for bindSheet half-modals per HarmonyOS UX Design spec.
   */
  static buildSheetMaterial(styleKey: string): uiMaterial.Material | undefined {
    if (styleKey === 'off') {
      return undefined;
    }
    try {
      return new uiMaterial.ImmersiveMaterial({
        style: uiMaterial.ImmersiveStyle.ULTRA_THICK,
        applyShadow: true,
        interactive: false
      });
    } catch (e) {
      return undefined;
    }
  }

  /**
   * Build explicit API 15+ LengthMetrics corner radius for .bindSheet SheetOptions.radius
   * (accepts LengthMetrics | BorderRadiuses | LocalizedBorderRadiuses per common.d.ts).
   */
  static buildSheetRadius(radiusVp: number = 24): LengthMetrics {
    const safeVp: number = radiusVp > 0 ? radiusVp : 24;
    return LengthMetrics.vp(safeVp);
  }

  /**
   * Build immersive material for native Select trigger button (API 26+).
   */
  static buildSelectButtonMaterial(styleKey: string): uiMaterial.Material | undefined {
    if (styleKey === 'off') {
      try {
        return uiMaterial.Material.empty;
      } catch (e) {
        return undefined;
      }
    }
    try {
      return new uiMaterial.ImmersiveMaterial({
        style: styleKey === 'regular' ? uiMaterial.ImmersiveStyle.THIN : uiMaterial.ImmersiveStyle.ULTRA_THIN,
        applyShadow: true,
        interactive: true,
        lightEffect: {}
      });
    } catch (e) {
      return undefined;
    }
  }

  /**
   * Build immersive material for native Select floating dropdown menu (API 26+).
   */
  static buildSelectMenuMaterial(styleKey: string): uiMaterial.Material | undefined {
    if (styleKey === 'off') {
      return undefined;
    }
    try {
      return new uiMaterial.ImmersiveMaterial({
        style: styleKey === 'regular' ? uiMaterial.ImmersiveStyle.REGULAR : uiMaterial.ImmersiveStyle.THIN,
        applyShadow: true,
        interactive: false
      });
    } catch (e) {
      return undefined;
    }
  }

  static buildHdsMaterialEffect(styleKey: string): SystemMaterialParams {
    if (styleKey === 'off') {
      const noneParams: SystemMaterialParams = {
        materialType: hdsMaterial.MaterialType.NONE,
        materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
      };
      return noneParams;
    }
    let level: hdsMaterial.MaterialLevel = hdsMaterial.MaterialLevel.ADAPTIVE;
    if (styleKey === 'ultra_thin') {
      level = hdsMaterial.MaterialLevel.EXQUISITE;
    } else if (styleKey === 'regular') {
      level = hdsMaterial.MaterialLevel.GENTLE;
    }
    const params: SystemMaterialParams = {
      materialType: hdsMaterial.MaterialType.IMMERSIVE,
      materialLevel: level
    };
    return params;
  }

  /**
   * Compute exact HdsNavigation titleBar height (status bar + MINI bar + optional bottomBuilder).
   */
  static titleBarTotalHeight(topAvoidHeight: number, hasBottomBuilder: boolean): number {
    const safeTop: number = topAvoidHeight > 0 ? topAvoidHeight : 36;
    return safeTop + 56 + (hasBottomBuilder ? 48 : 0);
  }

  /**
   * Official HarmonyOS API 26 HdsNavigation / HdsNavDestination immersive light titleBar style.
   * Pairs ScrollEffectType.IMMERSIVE_GRADIENT_BLUR with hdsMaterial.MaterialType.IMMERSIVE without
   * overriding blurRadius/maskExtraHeight so native optical material stays active in every state
   * (non-hidden top, scrolling under, and collapsing).
   */
  static buildTitleBarStyle(styleKey: string): TitleBarStyleOptions {
    const titleBarStyle: TitleBarStyleOptions = {
      scrollEffectOpts: {
        enableScrollEffect: true,
        scrollEffectType: ScrollEffectType.IMMERSIVE_GRADIENT_BLUR
      },
      originalStyle: {
        backgroundStyle: {
          backgroundColor: Color.Transparent,
          maskExtraHeight: 0
        },
        contentStyle: {
          titleStyle: {
            mainTitleColor: $r('app.color.text_primary'),
            subTitleColor: $r('app.color.text_tertiary')
          },
          menuStyle: {
            iconColor: $r('app.color.text_primary')
          },
          backIconStyle: {
            iconColor: $r('app.color.text_primary')
          }
        }
      },
      scrollEffectStyle: {
        backgroundStyle: {
          backgroundColor: Color.Transparent
        },
        contentStyle: {
          titleStyle: {
            mainTitleColor: $r('app.color.text_primary'),
            subTitleColor: $r('app.color.text_tertiary')
          },
          menuStyle: {
            iconColor: $r('app.color.text_primary')
          },
          backIconStyle: {
            iconColor: $r('app.color.text_primary')
          }
        }
      },
      systemMaterialEffect: ImmersiveHelper.buildHdsMaterialEffect(styleKey)
    };
    return titleBarStyle;
  }

  static triggerLightHaptic(enabled: boolean): void {
    if (!enabled) {
      return;
    }
    try {
      vibrator.startVibration({
        type: 'time',
        duration: 14
      }, {
        id: 0,
        usage: 'touch'
      }).catch(() => {
        // Ignore devices without vibrator hardware
      });
    } catch (e) {
      hilog.debug(LOG_DOMAIN, LOG_TAG, 'Haptic unavailable on device');
    }
  }

  static isOnWifiOrUnmetered(): boolean {
    try {
      const netHandle: connection.NetHandle = connection.getDefaultNetSync();
      if (netHandle.netId <= 0) {
        return true;
      }
      const caps: connection.NetCapabilities = connection.getNetCapabilitiesSync(netHandle);
      if (caps.bearerTypes !== undefined && caps.bearerTypes.length > 0) {
        for (let i = 0; i < caps.bearerTypes.length; i++) {
          if (caps.bearerTypes[i] === connection.NetBearType.BEARER_WIFI ||
            caps.bearerTypes[i] === connection.NetBearType.BEARER_ETHERNET) {
            return true;
          }
        }
        return false;
      }
      return true;
    } catch (e) {
      return true;
    }
  }

  static shouldSkipBackgroundRefresh(
    hasCachedData: boolean,
    wifiOnly: boolean,
    freshMinutes: number,
    cacheAgeMinutes: number
  ): boolean {
    if (!hasCachedData) {
      return false;
    }
    if (wifiOnly && !ImmersiveHelper.isOnWifiOrUnmetered()) {
      return true;
    }
    if (freshMinutes > 0 && cacheAgeMinutes <= freshMinutes) {
      return true;
    }
    return false;
  }

  static pickImageUrl(large: string, common: string, medium: string, qualityMode: string): string {
    // Non-viewer surfaces must never pick raw /l/ images: prefer common/medium tiers.
    const preferClear: boolean = qualityMode === 'high' ||
      (qualityMode === 'auto' && ImmersiveHelper.isOnWifiOrUnmetered());
    if (preferClear) {
      if (common.length > 0) {
        return common;
      }
      if (medium.length > 0) {
        return medium;
      }
      return large;
    }
    if (medium.length > 0) {
      return medium;
    }
    if (common.length > 0) {
      return common;
    }
    return large;
  }
}
