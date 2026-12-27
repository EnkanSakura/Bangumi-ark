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

  aboutToAppear(): void {
    this.syncImage();
  }

  @Monitor('imgUrl')
  onImgUrlChange(): void {
    this.pixelMap = null;
    this.syncImage();
  }

  private syncImage(): void {
    if (this.imgUrl.length === 0) {
      this.useProxyFetch = false;
      this.pixelMap = null;
      return;
    }
    if (HttpClient.isCustomProxyActive()) {
      this.useProxyFetch = true;
      const cached: image.PixelMap | null = ProxyImageLoader.getCached(this.imgUrl);
      if (cached !== null) {
        this.pixelMap = cached;
        return;
      }
      const targetUrl: string = this.imgUrl;
      ProxyImageLoader.load(targetUrl).then((pm: image.PixelMap | null) => {
        if (this.imgUrl === targetUrl && pm !== null) {
          this.pixelMap = pm;
        }
      });
    } else {
      this.useProxyFetch = false;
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
