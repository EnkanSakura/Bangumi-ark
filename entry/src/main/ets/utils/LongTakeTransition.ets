import { componentUtils, curves, UIContext } from '@kit.ArkUI';
import { RouteNames } from '../common/Constants';
import { AppSessionStore } from '../viewmodel/AppSessionStore';

export interface CardRectSnapshot {
  cardId: string;
  xVp: number;
  yVp: number;
  widthVp: number;
  heightVp: number;
  radiusVp: number;
  capturedWindowWidthVp?: number;
  capturedWindowHeightVp?: number;
}

export interface LongTakeTargetCallbacks {
  onEnter: (rect: CardRectSnapshot, onComplete: () => void) => void;
  onExit: (rect: CardRectSnapshot, onComplete: () => void) => void;
}

export interface LongTakeTransform {
  scaleX: number;
  scaleY: number;
  translateX: number;
  translateY: number;
  radiusVp: number;
}

/**
 * Pure ArkUI API 26 Card-Expand Long-Take Transition coordinator for HdsNavigation + HdsNavDestination.
 * Preserves native transparent IMMERSIVE_GRADIENT_BLUR HdsNavDestination titleBar while delivering
 * spring-driven card-origin expand (push) and card-target shrink (pop) transitions.
 */
export class LongTakeTransitionManager {
  private static instance: LongTakeTransitionManager | null = null;

  private pendingCardRect: CardRectSnapshot | null = null;
  private activeRectByDestId: Map<string, CardRectSnapshot> = new Map<string, CardRectSnapshot>();
  private targetsByDestId: Map<string, LongTakeTargetCallbacks> = new Map<string, LongTakeTargetCallbacks>();
  private hostOriginX: number = 0;
  private hostOriginY: number = 0;

  static getInstance(): LongTakeTransitionManager {
    if (LongTakeTransitionManager.instance === null) {
      LongTakeTransitionManager.instance = new LongTakeTransitionManager();
    }
    return LongTakeTransitionManager.instance;
  }

  static computeInitialTransform(
    rect: CardRectSnapshot,
    containerW: number,
    containerH: number,
    originX: number = 0,
    originY: number = 0
  ): LongTakeTransform {
    const safeW: number = containerW > 120 ? containerW : 390;
    const safeH: number = containerH > 200 ? containerH : 844;
    const rawScaleX: number = rect.widthVp / safeW;
    const rawScaleY: number = rect.heightVp / safeH;
    const scaleX: number = Math.max(0.24, Math.min(0.96, rawScaleX));
    const scaleY: number = Math.max(0.14, Math.min(0.96, rawScaleY));
    const localCardCenterX: number = (rect.xVp - originX) + rect.widthVp / 2;
    const localCardCenterY: number = (rect.yVp - originY) + rect.heightVp / 2;
    const translateX: number = localCardCenterX - safeW / 2;
    const translateY: number = localCardCenterY - safeH / 2;
    return {
      scaleX: scaleX,
      scaleY: scaleY,
      translateX: translateX,
      translateY: translateY,
      radiusVp: rect.radiusVp > 0 ? rect.radiusVp : 14
    };
  }

  static createSpringCurve(isPop: boolean): ICurve {
    return isPop
      ? curves.interpolatingSpring(0, 1, 342, 36)
      : curves.interpolatingSpring(0, 1, 328, 34);
  }

  static hasViewportChangedSignificantly(
    capturedWidthVp: number | undefined,
    capturedHeightVp: number | undefined,
    currentWidthVp: number,
    currentHeightVp: number
  ): boolean {
    if (capturedWidthVp === undefined || capturedHeightVp === undefined ||
      capturedWidthVp <= 0 || capturedHeightVp <= 0 ||
      currentWidthVp <= 0 || currentHeightVp <= 0) {
      return false;
    }
    const widthDelta: number = Math.abs(currentWidthVp - capturedWidthVp);
    const heightDelta: number = Math.abs(currentHeightVp - capturedHeightVp);
    return widthDelta >= 48 || heightDelta >= 48;
  }

  updateHostOrigin(originX: number, originY: number): void {
    this.hostOriginX = originX;
    this.hostOriginY = originY;
  }

  getHostOriginX(): number {
    return this.hostOriginX;
  }

  getHostOriginY(): number {
    return this.hostOriginY;
  }

  captureCardRect(uiContext: UIContext, cardId: string, radiusVp: number): CardRectSnapshot | null {
    if (cardId.length === 0) {
      return null;
    }
    try {
      const info: componentUtils.ComponentInfo = uiContext.getComponentUtils().getRectangleById(cardId);
      const widthVp: number = uiContext.px2vp(info.size.width);
      const heightVp: number = uiContext.px2vp(info.size.height);
      if (widthVp < 24 || heightVp < 24) {
        return null;
      }
      const session: AppSessionStore = AppSessionStore.getInstance();
      const snap: CardRectSnapshot = {
        cardId: cardId,
        xVp: uiContext.px2vp(info.windowOffset.x),
        yVp: uiContext.px2vp(info.windowOffset.y),
        widthVp: widthVp,
        heightVp: heightVp,
        radiusVp: radiusVp,
        capturedWindowWidthVp: session.windowWidthVp,
        capturedWindowHeightVp: session.windowHeightVp
      };
      this.pendingCardRect = snap;
      return snap;
    } catch (e) {
      this.pendingCardRect = null;
      return null;
    }
  }

  clearPending(): void {
    this.pendingCardRect = null;
  }

  registerTarget(navDestId: string, callbacks: LongTakeTargetCallbacks): void {
    if (navDestId.length === 0) {
      return;
    }
    this.targetsByDestId.set(navDestId, callbacks);
  }

  unregisterTarget(navDestId: string): void {
    if (navDestId.length === 0) {
      return;
    }
    this.targetsByDestId.delete(navDestId);
    this.activeRectByDestId.delete(navDestId);
  }

  createCustomTransition(
    from: NavContentInfo,
    to: NavContentInfo,
    operation: NavigationOperation,
    uiContext: UIContext,
    onStart: () => void,
    onEnd: () => void,
    reduceMotion: boolean = false
  ): NavigationAnimatedTransition | undefined {
    if (reduceMotion) {
      this.pendingCardRect = null;
      return undefined;
    }
    if (operation === NavigationOperation.PUSH && to.name === RouteNames.SUBJECT_DETAIL) {
      const rect: CardRectSnapshot | null = this.pendingCardRect;
      this.pendingCardRect = null;
      const toId: string = to.navDestinationId ?? '';
      if (rect === null || toId.length === 0) {
        return undefined;
      }
      this.activeRectByDestId.set(toId, rect);
      let finished: boolean = false;
      let timerId: number = -1;
      const clearFallbackTimer = (): void => {
        if (timerId >= 0) {
          clearTimeout(timerId);
          timerId = -1;
        }
      };
      const transition: NavigationAnimatedTransition = {
        timeout: 700,
        onTransitionEnd: (_success: boolean) => {
          clearFallbackTimer();
          if (!finished) {
            finished = true;
            onEnd();
          }
        },
        transition: (proxy: NavigationTransitionProxy) => {
          const safeDone = (): void => {
            if (finished) {
              return;
            }
            finished = true;
            clearFallbackTimer();
            try {
              proxy.finishTransition();
            } catch (e) {
              // Ignore if proxy already disposed
            }
            onEnd();
          };
          onStart();
          const cb: LongTakeTargetCallbacks | undefined = this.targetsByDestId.get(toId);
          if (cb !== undefined) {
            timerId = setTimeout(() => {
              timerId = -1;
              safeDone();
            }, 560);
            cb.onEnter(rect, safeDone);
          } else {
            safeDone();
          }
        }
      };
      return transition;
    }

    if (operation === NavigationOperation.POP && from.name === RouteNames.SUBJECT_DETAIL) {
      const fromId: string = from.navDestinationId ?? '';
      const storedRect: CardRectSnapshot | undefined = fromId.length > 0
        ? this.activeRectByDestId.get(fromId)
        : undefined;
      if (storedRect === undefined) {
        return undefined;
      }
      const session: AppSessionStore = AppSessionStore.getInstance();
      if (LongTakeTransitionManager.hasViewportChangedSignificantly(
        storedRect.capturedWindowWidthVp,
        storedRect.capturedWindowHeightVp,
        session.windowWidthVp,
        session.windowHeightVp
      )) {
        this.activeRectByDestId.delete(fromId);
        return undefined;
      }
      // Refresh live position in case list scrolled while viewport remained stable
      const refreshed: CardRectSnapshot | null = this.captureCardRect(uiContext, storedRect.cardId, storedRect.radiusVp);
      this.pendingCardRect = null;
      const targetRect: CardRectSnapshot = refreshed !== null ? refreshed : storedRect;
      let finished: boolean = false;
      let timerId: number = -1;
      const clearFallbackTimer = (): void => {
        if (timerId >= 0) {
          clearTimeout(timerId);
          timerId = -1;
        }
      };
      const transition: NavigationAnimatedTransition = {
        timeout: 620,
        onTransitionEnd: (_success: boolean) => {
          clearFallbackTimer();
          this.activeRectByDestId.delete(fromId);
          if (!finished) {
            finished = true;
            onEnd();
          }
        },
        transition: (proxy: NavigationTransitionProxy) => {
          const safeDone = (): void => {
            if (finished) {
              return;
            }
            finished = true;
            clearFallbackTimer();
            this.activeRectByDestId.delete(fromId);
            try {
              proxy.finishTransition();
            } catch (e) {
              // Ignore
            }
            onEnd();
          };
          onStart();
          const cb: LongTakeTargetCallbacks | undefined = this.targetsByDestId.get(fromId);
          if (cb !== undefined) {
            timerId = setTimeout(() => {
              timerId = -1;
              safeDone();
            }, 520);
            cb.onExit(targetRect, safeDone);
          } else {
            safeDone();
          }
        }
      };
      return transition;
    }

    return undefined;
  }
}
