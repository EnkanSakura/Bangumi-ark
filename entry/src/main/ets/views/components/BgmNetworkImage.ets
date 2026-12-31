import { image } from '@kit.ImageKit';
import { HttpClient } from '../../utils/HttpClient';
import { ProxyImageLoader } from '../../utils/ProxyImageLoader';

@ComponentV2
export struct BgmNetworkImage {
  @Param imgUrl: string = '';
  @Param imgWidth: number = 64;
  @Param imgHeight: number = 64;
  @Param imgRadius: number = 8;
  @Param fallbackIcon: Resource = $r('sys.symbol.picture');
  @Param fallbackIconSize: number = 20;

  @Local pixelMap: image.PixelMap | null = null;
  @Local useProxyFetch: boolean = false;
  private heldProxyUrl: string = '';
  private isAlive: boolean = true;

  aboutToAppear(): void {
    this.isAlive = true;
    this.syncImage();
  }

  aboutToDisappear(): void {
    this.isAlive = false;
    this.pixelMap = null;
    this.releaseHeldRef();
  }

  @Monitor('imgUrl')
  onImgUrlChange(): void {
    this.pixelMap = null;
    this.syncImage();
  }

  private releaseHeldRef(): void {
    if (this.heldProxyUrl.length > 0) {
      ProxyImageLoader.releaseRef(this.heldProxyUrl);
      this.heldProxyUrl = '';
    }
  }

  private acquireUrl(url: string): void {
    if (this.heldProxyUrl === url) {
      return;
    }
    this.releaseHeldRef();
    if (url.length > 0) {
      ProxyImageLoader.acquire(url);
      this.heldProxyUrl = url;
    }
  }

  private computeMaxEdgePx(): number {
    const maxVp: number = Math.max(this.imgWidth, this.imgHeight, 48);
    let px: number = Math.round(maxVp * 3);
    try {
      px = Math.round(this.getUIContext().vp2px(maxVp));
    } catch (e) {
      px = Math.round(maxVp * 3);
    }
    return Math.min(960, Math.max(192, px));
  }

  private syncImage(): void {
    if (this.imgUrl.length === 0) {
      this.useProxyFetch = false;
      this.pixelMap = null;
      this.releaseHeldRef();
      return;
    }
    if (HttpClient.isCustomProxyActive()) {
      this.useProxyFetch = true;
      const targetUrl: string = this.imgUrl;
      this.acquireUrl(targetUrl);
      const cached: image.PixelMap | null = ProxyImageLoader.getCached(targetUrl);
      if (cached !== null) {
        this.pixelMap = cached;
        return;
      }
      const maxEdgePx: number = this.computeMaxEdgePx();
      ProxyImageLoader.load(targetUrl, maxEdgePx).then((pm: image.PixelMap | null) => {
        if (this.isAlive && this.imgUrl === targetUrl && pm !== null) {
          this.pixelMap = pm;
        }
      });
    } else {
      this.useProxyFetch = false;
      this.pixelMap = null;
      this.releaseHeldRef();
    }
  }

  build() {
    if (this.imgUrl.length === 0) {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph(this.fallbackIcon)
          .fontSize(this.fallbackIconSize)
          .fontColor([$r('app.color.text_tertiary')])
      }
      .width(this.imgWidth)
      .height(this.imgHeight)
      .borderRadius(this.imgRadius)
      .backgroundColor($r('app.color.bg_surface_muted'))
    } else if (this.useProxyFetch) {
      if (this.pixelMap !== null) {
        Image(this.pixelMap)
          .width(this.imgWidth)
          .height(this.imgHeight)
          .objectFit(ImageFit.Cover)
          .borderRadius(this.imgRadius)
          .backgroundColor($r('app.color.bg_surface_muted'))
      } else {
        Stack({ alignContent: Alignment.Center }) {
          SymbolGlyph(this.fallbackIcon)
            .fontSize(this.fallbackIconSize)
            .fontColor([$r('app.color.text_tertiary')])
        }
        .width(this.imgWidth)
        .height(this.imgHeight)
        .borderRadius(this.imgRadius)
        .backgroundColor($r('app.color.bg_surface_muted'))
      }
    } else {
      Image(this.imgUrl)
        .width(this.imgWidth)
        .height(this.imgHeight)
        .objectFit(ImageFit.Cover)
        .borderRadius(this.imgRadius)
        .backgroundColor($r('app.color.bg_surface_muted'))
    }
  }
}
