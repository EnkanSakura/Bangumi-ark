import { image } from '@kit.ImageKit';
import { DesignTokens } from '../../common/DesignTokens';
import { ReactionItem } from '../../model/BangumiModels';
import { HttpClient } from '../../utils/HttpClient';
import { ProxyImageLoader } from '../../utils/ProxyImageLoader';
import {
  RichBlock,
  RichContentDoc,
  RichContentParser,
  RichGalleryImage,
  RichInlineNode
} from '../../utils/RichContentParser';
import { AppSessionStore } from '../../viewmodel/AppSessionStore';
import { ImageViewerItem } from './ImageViewer';

const MIN_EMOJI_VP: number = 18;
const MAX_EMOJI_VP: number = 28;
const MAX_BLOCK_IMAGE_H_VP: number = 480;
const MIN_BLOCK_IMAGE_H_VP: number = 64;
const PLACEHOLDER_IMAGE_H_VP: number = 132;

@ComponentV2
struct ReactionEmojiIcon {
  @Param emojiUrl: string = '';
  @Param iconSize: number = 16;
  @Param fallbackLabel: string = '';

  @Local pixelMap: image.PixelMap | null = null;
  @Local localUri: string = '';
  /** Loader mode: direct, proxy_file, proxy_pm, or failed. */
  @Local mode: string = 'direct';
  private heldProxyUrl: string = '';
  private isAlive: boolean = true;

  aboutToAppear(): void {
    this.isAlive = true;
    this.syncSource();
  }

  aboutToDisappear(): void {
    this.isAlive = false;
    this.pixelMap = null;
    this.releaseHeldRef();
  }

  @Monitor('emojiUrl')
  onUrlChanged(): void {
    this.pixelMap = null;
    this.localUri = '';
    this.syncSource();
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

  private syncSource(): void {
    if (this.emojiUrl.length === 0) {
      this.mode = 'failed';
      return;
    }
    if (!HttpClient.isCustomProxyActive()) {
      this.releaseHeldRef();
      this.mode = 'direct';
      return;
    }
    const targetUrl: string = this.emojiUrl;
    if (ProxyImageLoader.isAnimatedCandidateUrl(targetUrl)) {
      this.mode = 'proxy_file';
      ProxyImageLoader.ensureLocalFileUri(targetUrl).then((uri: string) => {
        if (!this.isAlive || this.emojiUrl !== targetUrl) {
          return;
        }
        if (uri.length > 0) {
          this.localUri = uri;
        } else {
          this.loadStaticFallback(targetUrl);
        }
      });
    } else {
      this.loadStaticFallback(targetUrl);
    }
  }

  private loadStaticFallback(targetUrl: string): void {
    this.mode = 'proxy_pm';
    this.acquireUrl(targetUrl);
    const cached: image.PixelMap | null = ProxyImageLoader.getCached(targetUrl);
    if (cached !== null) {
      this.pixelMap = cached;
      return;
    }
    ProxyImageLoader.load(targetUrl, 96).then((pm: image.PixelMap | null) => {
      if (!this.isAlive || this.emojiUrl !== targetUrl) {
        return;
      }
      if (pm !== null) {
        this.pixelMap = pm;
      } else {
        this.mode = 'failed';
      }
    });
  }

  build() {
    if (this.mode === 'direct') {
      Image(this.emojiUrl)
        .width(this.iconSize)
        .height(this.iconSize)
        .objectFit(ImageFit.Contain)
        .onError(() => {
          this.mode = 'failed';
        })
    } else if (this.mode === 'proxy_file' && this.localUri.length > 0) {
      Image(this.localUri)
        .width(this.iconSize)
        .height(this.iconSize)
        .objectFit(ImageFit.Contain)
        .onError(() => {
          this.loadStaticFallback(this.emojiUrl);
        })
    } else if (this.mode === 'proxy_pm' && this.pixelMap !== null) {
      Image(this.pixelMap)
        .width(this.iconSize)
        .height(this.iconSize)
        .objectFit(ImageFit.Contain)
    } else {
      if (this.fallbackLabel.length > 0) {
        Text(this.fallbackLabel)
          .fontSize(10)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
      } else {
        Column()
          .width(0)
          .height(0)
      }
    }
  }
}

/**
 * Read-only Bangumi reactions ("贴贴") capsule row rendered beneath posts and replies.
 */
@ComponentV2
export struct BgmReactionsBar {
  @Param reactions: ReactionItem[] = [];
  @Local session: AppSessionStore = AppSessionStore.getInstance();

  private chipLabel(item: ReactionItem): string {
    if (item.label.length > 0) {
      return item.label;
    }
    if (item.value.length > 0) {
      return `#${item.value}`;
    }
    return '贴贴';
  }

  build() {
    if (this.reactions.length > 0) {
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.reactions, (item: ReactionItem, idx: number) => {
          Row({ space: 4 }) {
            if (item.emojiUrl.length > 0) {
              ReactionEmojiIcon({
                emojiUrl: item.emojiUrl,
                iconSize: 16,
                fallbackLabel: this.chipLabel(item)
              })
            } else {
              Text(this.chipLabel(item))
                .fontSize(10)
                .fontColor(item.selected ? this.session.accentStrongColor() : $r('app.color.text_secondary'))
                .maxLines(1)
            }
            if (item.count > 0) {
              Text(`${item.count}`)
                .fontSize(11)
                .fontWeight(item.selected ? FontWeight.Bold : FontWeight.Medium)
                .fontColor(item.selected ? this.session.accentStrongColor() : $r('app.color.text_secondary'))
                .maxLines(1)
            }
          }
          .height(24)
          .padding({ left: 7, right: 7 })
          .borderRadius(DesignTokens.RADIUS_PILL)
          .backgroundColor(item.selected ? this.session.accentSoftColor() : $r('app.color.bg_surface_muted'))
          .border({
            width: item.selected ? 0.8 : 0.5,
            color: item.selected ? this.session.accentStrongColor() : $r('app.color.border_subtle')
          })
          .alignItems(VerticalAlign.Center)
          .margin({ right: 6, top: 6 })
        }, (item: ReactionItem, idx: number) => `rx_${item.value}_${idx}_${item.count}`)
      }
      .width('100%')
    }
  }
}

@ComponentV2
struct RichBlockImage {
  @Param imgUrl: string = '';
  @Param imgAlt: string = '';
  @Param imgHref: string = '';
  @Param imgIndex: number = 0;
  @Event onTapImage: (index: number) => void = (_idx: number) => {};
  @Event onTapLink: (url: string) => void = (_url: string) => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  @Local pixelMap: image.PixelMap | null = null;
  @Local localUri: string = '';
  /** Loader mode: direct, proxy_file, or proxy_pm. */
  @Local loadMode: string = 'direct';
  @Local isLoading: boolean = false;
  @Local hasError: boolean = false;
  @Local retrySeq: number = 0;
  @Local containerW: number = 0;
  @Local srcW: number = 0;
  @Local srcH: number = 0;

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
  onUrlChange(): void {
    this.pixelMap = null;
    this.localUri = '';
    this.srcW = 0;
    this.srcH = 0;
    this.hasError = false;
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
    const baseVp: number = this.containerW > 0 ? this.containerW : 360;
    let px: number = Math.round(baseVp * 3);
    try {
      px = Math.round(this.getUIContext().vp2px(baseVp));
    } catch (e) {
      px = Math.round(baseVp * 3);
    }
    return Math.min(1080, Math.max(480, px));
  }

  private syncImage(): void {
    if (this.imgUrl.length === 0) {
      this.hasError = true;
      this.isLoading = false;
      return;
    }
    this.hasError = false;
    if (!HttpClient.isCustomProxyActive()) {
      this.releaseHeldRef();
      this.loadMode = 'direct';
      this.isLoading = true;
      return;
    }
    const targetUrl: string = this.imgUrl;
    if (ProxyImageLoader.isAnimatedCandidateUrl(targetUrl)) {
      this.loadMode = 'proxy_file';
      this.isLoading = true;
      ProxyImageLoader.ensureLocalFileUri(targetUrl).then((uri: string) => {
        if (!this.isAlive || this.imgUrl !== targetUrl) {
          return;
        }
        if (uri.length > 0) {
          this.localUri = uri;
          this.isLoading = false;
        } else {
          this.loadProxyStatic(targetUrl);
        }
      });
    } else {
      this.loadProxyStatic(targetUrl);
    }
  }

  private loadProxyStatic(targetUrl: string): void {
    this.loadMode = 'proxy_pm';
    this.acquireUrl(targetUrl);
    const cached: image.PixelMap | null = ProxyImageLoader.getCached(targetUrl);
    if (cached !== null) {
      this.pixelMap = cached;
      this.isLoading = false;
      this.readPixelMapSize(cached);
      return;
    }
    this.isLoading = true;
    const maxEdgePx: number = this.computeMaxEdgePx();
    ProxyImageLoader.load(targetUrl, maxEdgePx).then((pm: image.PixelMap | null) => {
      if (!this.isAlive || this.imgUrl !== targetUrl) {
        return;
      }
      this.isLoading = false;
      if (pm !== null) {
        this.pixelMap = pm;
        this.readPixelMapSize(pm);
      } else {
        this.hasError = true;
      }
    });
  }

  private readPixelMapSize(pm: image.PixelMap): void {
    pm.getImageInfo().then((info: image.ImageInfo) => {
      if (this.isAlive && info.size.width > 0 && info.size.height > 0) {
        this.srcW = info.size.width;
        this.srcH = info.size.height;
      }
    }).catch(() => {
      // Ignore info read error
    });
  }

  private retry(): void {
    this.hasError = false;
    this.srcW = 0;
    this.srcH = 0;
    this.retrySeq = this.retrySeq + 1;
    this.syncImage();
  }

  private displayWidthConstraint(): number | string {
    if (this.srcW > 0 && this.srcW <= 96 && this.srcH > 0 && this.srcH <= 96) {
      return Math.max(48, this.srcW);
    }
    return '100%';
  }

  private displayHeightVp(): number {
    if (this.srcW <= 0 || this.srcH <= 0) {
      return PLACEHOLDER_IMAGE_H_VP;
    }
    if (this.srcW <= 96 && this.srcH <= 96) {
      return Math.max(48, this.srcH);
    }
    const widthVp: number = this.containerW > 0 ? this.containerW : 320;
    const ratioH: number = Math.round((widthVp * this.srcH) / this.srcW);
    return Math.min(MAX_BLOCK_IMAGE_H_VP, Math.max(MIN_BLOCK_IMAGE_H_VP, ratioH));
  }

  private directImageSrc(): string {
    if (this.retrySeq > 0) {
      return this.imgUrl.includes('?') ? `${this.imgUrl}&_r=${this.retrySeq}` : `${this.imgUrl}?_r=${this.retrySeq}`;
    }
    return this.imgUrl;
  }

  private showLinkCaption(): boolean {
    return this.imgHref.length > 0 && this.imgHref !== this.imgUrl;
  }

  build() {
    Column({ space: 4 }) {
      if (this.hasError) {
        Column({ space: 6 }) {
          SymbolGlyph($r('sys.symbol.picture'))
            .fontSize(24)
            .fontColor([$r('app.color.text_tertiary')])
          Text(this.imgAlt.length > 0 ? `${this.imgAlt}（加载失败，点击重试）` : '图片加载失败，点击重试')
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%')
        .height(92)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .backgroundColor($r('app.color.bg_surface_muted'))
        .borderRadius(DesignTokens.RADIUS_SM)
        .onClick(() => {
          this.retry();
        })
      } else {
        Stack({ alignContent: Alignment.Center }) {
          if (this.loadMode === 'direct') {
            Image(this.directImageSrc())
              .width(this.displayWidthConstraint())
              .height(this.displayHeightVp())
              .objectFit(ImageFit.Contain)
              .borderRadius(DesignTokens.RADIUS_SM)
              .backgroundColor($r('app.color.bg_surface_muted'))
              .onComplete((evt) => {
                if (evt !== undefined && evt.loadingStatus === 1) {
                  this.isLoading = false;
                  if (evt.width > 0 && evt.height > 0) {
                    this.srcW = evt.width;
                    this.srcH = evt.height;
                  }
                }
              })
              .onError(() => {
                this.isLoading = false;
                this.hasError = true;
              })
          } else if (this.loadMode === 'proxy_file' && this.localUri.length > 0) {
            Image(this.localUri)
              .width(this.displayWidthConstraint())
              .height(this.displayHeightVp())
              .objectFit(ImageFit.Contain)
              .borderRadius(DesignTokens.RADIUS_SM)
              .backgroundColor($r('app.color.bg_surface_muted'))
              .onComplete((evt) => {
                if (evt !== undefined && evt.loadingStatus === 1) {
                  this.isLoading = false;
                  if (evt.width > 0 && evt.height > 0) {
                    this.srcW = evt.width;
                    this.srcH = evt.height;
                  }
                }
              })
              .onError(() => {
                this.loadProxyStatic(this.imgUrl);
              })
          } else if (this.loadMode === 'proxy_pm' && this.pixelMap !== null) {
            Image(this.pixelMap)
              .width(this.displayWidthConstraint())
              .height(this.displayHeightVp())
              .objectFit(ImageFit.Contain)
              .borderRadius(DesignTokens.RADIUS_SM)
              .backgroundColor($r('app.color.bg_surface_muted'))
          } else {
            Column()
              .width('100%')
              .height(PLACEHOLDER_IMAGE_H_VP)
              .borderRadius(DesignTokens.RADIUS_SM)
              .backgroundColor($r('app.color.bg_surface_muted'))
          }

          if (this.isLoading) {
            LoadingProgress()
              .width(26)
              .height(26)
              .color(this.session.accentStrongColor())
          }
        }
        .width('100%')
        .borderRadius(DesignTokens.RADIUS_SM)
        .clip(true)
        .onClick(() => {
          this.onTapImage(this.imgIndex);
        })
      }

      if (this.showLinkCaption()) {
        Row({ space: 4 }) {
          SymbolGlyph($r('sys.symbol.link'))
            .fontSize(12)
            .fontColor([this.session.accentStrongColor()])
          Text('打开图片关联链接')
            .fontSize(11)
            .fontColor(this.session.accentStrongColor())
            .maxLines(1)
        }
        .padding({ top: 2, bottom: 2 })
        .onClick(() => {
          this.onTapLink(this.imgHref);
        })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .onAreaChange((_oldArea: Area, newArea: Area) => {
      const w: number = Number(newArea.width);
      if (w > 0 && Math.abs(w - this.containerW) > 1) {
        this.containerW = w;
      }
    })
  }
}

/**
 * Pure native ArkUI V2 rich-content renderer for Bangumi blogs, topics, and reply floors.
 * Supports inline smiles (GIF animated even under custom proxy via temp cache file URI),
 * responsive block images wired to ImageViewer, quotes, scrollable code blocks, lists,
 * horizontal rules, styled text, clickable links, and interactive tap-to-reveal spoiler masks.
 */
@ComponentV2
export struct BgmRichContentView {
  @Param contentHtml: string = '';
  @Param fallbackText: string = '';
  @Param baseFontSize: number = 14;
  @Param lineHeightRatio: number = 1.6;
  @Param textColor: ResourceColor = $r('app.color.text_primary');
  @Event onOpenLink: (url: string) => void = (_url: string) => {};
  @Event onOpenImages: (items: ImageViewerItem[], index: number) => void =
    (_items: ImageViewerItem[], _index: number) => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  @Local doc: RichContentDoc = new RichContentDoc();
  @Local revealedMaskIds: number[] = [];
  @Local emojiVersion: number = 0;

  private emojiUriMap: Map<string, string> = new Map<string, string>();
  private emojiPixelMapMap: Map<string, image.PixelMap> = new Map<string, image.PixelMap>();
  private failedEmojiUrls: Set<string> = new Set<string>();
  private heldEmojiUrls: string[] = [];
  private isAlive: boolean = true;

  aboutToAppear(): void {
    this.isAlive = true;
    this.rebuildDoc();
  }

  aboutToDisappear(): void {
    this.isAlive = false;
    this.releaseAllEmojiRefs();
    this.emojiPixelMapMap.clear();
    this.emojiUriMap.clear();
  }

  @Monitor('contentHtml')
  onContentHtmlChanged(): void {
    this.revealedMaskIds = [];
    this.rebuildDoc();
  }

  private releaseAllEmojiRefs(): void {
    for (let i: number = 0; i < this.heldEmojiUrls.length; i++) {
      ProxyImageLoader.releaseRef(this.heldEmojiUrls[i]);
    }
    this.heldEmojiUrls = [];
  }

  private rebuildDoc(): void {
    if (this.contentHtml.length === 0) {
      this.doc = new RichContentDoc();
      return;
    }
    const parsed: RichContentDoc = RichContentParser.parse(this.contentHtml, this.session.settings.webBaseUrl());
    this.doc = parsed;
    this.prefetchProxyEmojis(parsed);
  }

  private collectEmojiUrlsFromBlocks(blocks: RichBlock[], out: Set<string>): void {
    for (let i: number = 0; i < blocks.length; i++) {
      const b: RichBlock = blocks[i];
      if (b.kind === 'paragraph') {
        for (let j: number = 0; j < b.inlines.length; j++) {
          const n: RichInlineNode = b.inlines[j];
          if (n.kind === 'emoji' && n.imgUrl.length > 0) {
            out.add(n.imgUrl);
          }
        }
      } else if (b.kind === 'quote') {
        this.collectEmojiUrlsFromBlocks(b.children, out);
      } else if (b.kind === 'list') {
        for (let li: number = 0; li < b.listItems.length; li++) {
          this.collectEmojiUrlsFromBlocks(b.listItems[li], out);
        }
      }
    }
  }

  private prefetchProxyEmojis(doc: RichContentDoc): void {
    if (!HttpClient.isCustomProxyActive()) {
      return;
    }
    const urls: Set<string> = new Set<string>();
    this.collectEmojiUrlsFromBlocks(doc.blocks, urls);
    urls.forEach((url: string) => {
      if (this.emojiUriMap.has(url) || this.emojiPixelMapMap.has(url) || this.failedEmojiUrls.has(url)) {
        return;
      }
      if (ProxyImageLoader.isAnimatedCandidateUrl(url)) {
        ProxyImageLoader.ensureLocalFileUri(url).then((uri: string) => {
          if (!this.isAlive) {
            return;
          }
          if (uri.length > 0) {
            this.emojiUriMap.set(url, uri);
            this.emojiVersion = this.emojiVersion + 1;
          } else {
            this.loadStaticEmojiProxy(url);
          }
        });
      } else {
        this.loadStaticEmojiProxy(url);
      }
    });
  }

  private loadStaticEmojiProxy(url: string): void {
    if (this.heldEmojiUrls.indexOf(url) < 0) {
      ProxyImageLoader.acquire(url);
      this.heldEmojiUrls.push(url);
    }
    const cached: image.PixelMap | null = ProxyImageLoader.getCached(url);
    if (cached !== null) {
      this.emojiPixelMapMap.set(url, cached);
      this.emojiVersion = this.emojiVersion + 1;
      return;
    }
    ProxyImageLoader.load(url, 96).then((pm: image.PixelMap | null) => {
      if (!this.isAlive) {
        return;
      }
      if (pm !== null) {
        this.emojiPixelMapMap.set(url, pm);
      } else {
        this.failedEmojiUrls.add(url);
      }
      this.emojiVersion = this.emojiVersion + 1;
    });
  }

  private handleOpenImageAt(idx: number): void {
    const items: ImageViewerItem[] = [];
    const gallery: RichGalleryImage[] = this.doc.galleryImages;
    for (let i: number = 0; i < gallery.length; i++) {
      const g: RichGalleryImage = gallery[i];
      items.push({
        previewUrl: g.previewUrl,
        originalUrl: g.originalUrl,
        title: g.title
      });
    }
    if (items.length > 0) {
      this.onOpenImages(items, idx >= 0 && idx < items.length ? idx : 0);
    }
  }

  private isMaskRevealed(maskId: number): boolean {
    if (maskId < 0) {
      return false;
    }
    return this.revealedMaskIds.indexOf(maskId) >= 0;
  }

  private toggleMask(maskId: number): void {
    if (maskId < 0) {
      return;
    }
    const idx: number = this.revealedMaskIds.indexOf(maskId);
    if (idx >= 0) {
      const next: number[] = this.revealedMaskIds.slice();
      next.splice(idx, 1);
      this.revealedMaskIds = next;
    } else {
      const next: number[] = this.revealedMaskIds.slice();
      next.push(maskId);
      this.revealedMaskIds = next;
    }
  }

  private maskHiddenBgColor(): string {
    return this.session.isEffectiveDarkMode() ? '#4B4E56' : '#555555';
  }

  private maskRevealedBgColor(): string {
    return this.session.isEffectiveDarkMode() ? '#33FFFFFF' : '#1A000000';
  }

  private inlineCodeBgColor(): string {
    return this.session.isEffectiveDarkMode() ? '#26FFFFFF' : '#14000000';
  }

  private resolveSpanFontSize(node: RichInlineNode): number {
    if (node.fontSize > 0) {
      return this.session.settings.scaledReaderFont(node.fontSize);
    }
    if (node.isCode) {
      return Math.max(11, this.baseFontSize - 1);
    }
    return this.baseFontSize;
  }

  private resolveSpanFontColor(node: RichInlineNode): ResourceColor {
    if (node.masked && !this.isMaskRevealed(node.maskId)) {
      return this.maskHiddenBgColor();
    }
    if (node.kind === 'link' || node.href.length > 0) {
      return this.session.accentStrongColor();
    }
    if (node.color.length > 0) {
      const adapted: string = RichContentParser.adaptColorForTheme(node.color, this.session.isEffectiveDarkMode());
      if (adapted.length > 0) {
        return adapted;
      }
    }
    return this.textColor;
  }

  private resolveSpanBackground(node: RichInlineNode): TextBackgroundStyle {
    if (node.masked) {
      return {
        color: this.isMaskRevealed(node.maskId) ? this.maskRevealedBgColor() : this.maskHiddenBgColor(),
        radius: 3
      };
    }
    if (node.isCode) {
      return {
        color: this.inlineCodeBgColor(),
        radius: 3
      };
    }
    return { color: Color.Transparent };
  }

  private resolveSpanDecoration(node: RichInlineNode): DecorationStyleInterface {
    if (node.masked && !this.isMaskRevealed(node.maskId)) {
      return { type: TextDecorationType.None };
    }
    if (node.strikethrough) {
      return { type: TextDecorationType.LineThrough };
    }
    if (node.underline || node.kind === 'link' || node.href.length > 0) {
      return { type: TextDecorationType.Underline };
    }
    return { type: TextDecorationType.None };
  }

  private resolveSpanFontWeight(node: RichInlineNode): FontWeight {
    return node.bold ? FontWeight.Bold : FontWeight.Normal;
  }

  private resolveSpanFontStyle(node: RichInlineNode): FontStyle {
    return node.italic ? FontStyle.Italic : FontStyle.Normal;
  }

  private resolveSpanFontFamily(node: RichInlineNode): string {
    return node.isCode ? 'monospace' : '';
  }

  private resolveTextAlign(align: string): TextAlign {
    if (align === 'center') {
      return TextAlign.Center;
    }
    if (align === 'end') {
      return TextAlign.End;
    }
    return TextAlign.Start;
  }

  private emojiSizeVp(): number {
    return Math.min(MAX_EMOJI_VP, Math.max(MIN_EMOJI_VP, Math.round(this.baseFontSize * 1.35)));
  }

  private lineHeightVp(): number {
    return Math.round(this.baseFontSize * this.lineHeightRatio);
  }

  private useDirectEmoji(url: string): boolean {
    if (this.emojiVersion < 0) {
      return false;
    }
    return !HttpClient.isCustomProxyActive() && !this.failedEmojiUrls.has(url);
  }

  private proxyEmojiUri(url: string): string {
    if (this.emojiVersion < 0) {
      return '';
    }
    if (this.failedEmojiUrls.has(url)) {
      return '';
    }
    return this.emojiUriMap.get(url) ?? '';
  }

  private proxyEmojiPixelMap(url: string): image.PixelMap | null {
    if (this.emojiVersion < 0) {
      return null;
    }
    if (this.failedEmojiUrls.has(url)) {
      return null;
    }
    return this.emojiPixelMapMap.get(url) ?? null;
  }

  private hasProxyEmojiPixelMap(url: string): boolean {
    return this.proxyEmojiPixelMap(url) !== null;
  }

  private handleInlineNodeTap(node: RichInlineNode): void {
    if (node.masked) {
      if (!this.isMaskRevealed(node.maskId)) {
        this.toggleMask(node.maskId);
        return;
      }
      if (node.href.length > 0) {
        this.onOpenLink(node.href);
        return;
      }
      this.toggleMask(node.maskId);
      return;
    }
    if (node.href.length > 0) {
      this.onOpenLink(node.href);
    }
  }

  private markEmojiFailed(url: string): void {
    if (!this.failedEmojiUrls.has(url)) {
      this.failedEmojiUrls.add(url);
      this.emojiVersion = this.emojiVersion + 1;
    }
  }

  private handleProxyGifEmojiError(url: string): void {
    this.emojiUriMap.delete(url);
    if (HttpClient.isCustomProxyActive() && !this.emojiPixelMapMap.has(url)) {
      this.loadStaticEmojiProxy(url);
    } else {
      this.markEmojiFailed(url);
    }
  }

  private isInteractiveInline(node: RichInlineNode): boolean {
    return node.masked || node.href.length > 0;
  }

  private bulletText(ordered: boolean, idx: number): string {
    return ordered ? `${idx + 1}.` : '•';
  }

  @Builder
  private buildEmojiSpan(node: RichInlineNode) {
    if (node.masked && !this.isMaskRevealed(node.maskId)) {
      Span('[表情]')
        .fontSize(this.baseFontSize)
        .fontColor(this.maskHiddenBgColor())
        .textBackgroundStyle({ color: this.maskHiddenBgColor(), radius: 3 })
        .onClick(() => {
          this.handleInlineNodeTap(node);
        })
    } else if (this.useDirectEmoji(node.imgUrl)) {
      ImageSpan(node.imgUrl)
        .width(this.emojiSizeVp())
        .height(this.emojiSizeVp())
        .objectFit(ImageFit.Contain)
        .verticalAlign(ImageSpanAlignment.CENTER)
        .onError(() => {
          this.markEmojiFailed(node.imgUrl);
        })
        .onClick(() => {
          this.handleInlineNodeTap(node);
        })
    } else if (this.proxyEmojiUri(node.imgUrl).length > 0) {
      ImageSpan(this.proxyEmojiUri(node.imgUrl))
        .width(this.emojiSizeVp())
        .height(this.emojiSizeVp())
        .objectFit(ImageFit.Contain)
        .verticalAlign(ImageSpanAlignment.CENTER)
        .onError(() => {
          this.handleProxyGifEmojiError(node.imgUrl);
        })
        .onClick(() => {
          this.handleInlineNodeTap(node);
        })
    } else if (this.hasProxyEmojiPixelMap(node.imgUrl)) {
      ImageSpan(this.proxyEmojiPixelMap(node.imgUrl) as image.PixelMap)
        .width(this.emojiSizeVp())
        .height(this.emojiSizeVp())
        .objectFit(ImageFit.Contain)
        .verticalAlign(ImageSpanAlignment.CENTER)
        .onError(() => {
          this.markEmojiFailed(node.imgUrl);
        })
        .onClick(() => {
          this.handleInlineNodeTap(node);
        })
    } else {
      Span(node.alt.length > 0 ? node.alt : '[表情]')
        .fontSize(this.baseFontSize)
        .fontColor($r('app.color.text_tertiary'))
        .onClick(() => {
          this.handleInlineNodeTap(node);
        })
    }
  }

  @Builder
  private buildParagraphBlock(block: RichBlock) {
    Text() {
      ForEach(block.inlines, (node: RichInlineNode, nIdx: number) => {
        if (node.kind === 'br') {
          Span('\n')
        } else if (node.kind === 'emoji') {
          this.buildEmojiSpan(node)
        } else if (this.isInteractiveInline(node)) {
          Span(node.text)
            .fontSize(this.resolveSpanFontSize(node))
            .fontColor(this.resolveSpanFontColor(node))
            .fontWeight(this.resolveSpanFontWeight(node))
            .fontStyle(this.resolveSpanFontStyle(node))
            .fontFamily(this.resolveSpanFontFamily(node))
            .decoration(this.resolveSpanDecoration(node))
            .textBackgroundStyle(this.resolveSpanBackground(node))
            .onClick(() => {
              this.handleInlineNodeTap(node);
            })
        } else {
          Span(node.text)
            .fontSize(this.resolveSpanFontSize(node))
            .fontColor(this.resolveSpanFontColor(node))
            .fontWeight(this.resolveSpanFontWeight(node))
            .fontStyle(this.resolveSpanFontStyle(node))
            .fontFamily(this.resolveSpanFontFamily(node))
            .decoration(this.resolveSpanDecoration(node))
            .textBackgroundStyle(this.resolveSpanBackground(node))
        }
      }, (node: RichInlineNode, nIdx: number) => `in_${nIdx}_${node.kind}_${node.maskId}_${node.text.length}`)
    }
    .width('100%')
    .fontSize(this.baseFontSize)
    .fontColor(this.textColor)
    .lineHeight(this.lineHeightVp())
    .textAlign(this.resolveTextAlign(block.align))
    .copyOption(CopyOptions.InApp)
  }

  @Builder
  private buildCodeBlock(block: RichBlock) {
    Scroll() {
      Text(block.codeText)
        .fontSize(Math.max(11, this.baseFontSize - 1))
        .fontFamily('monospace')
        .fontColor($r('app.color.text_primary'))
        .lineHeight(Math.round(Math.max(11, this.baseFontSize - 1) * 1.5))
        .copyOption(CopyOptions.InApp)
    }
    .width('100%')
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .align(Alignment.Start)
    .padding(10)
    .backgroundColor($r('app.color.bg_surface_muted'))
    .borderRadius(DesignTokens.RADIUS_SM)
    .border({ width: 0.5, color: $r('app.color.border_subtle') })
  }

  @Builder
  private buildLeafBlock(block: RichBlock) {
    if (block.kind === 'paragraph') {
      this.buildParagraphBlock(block)
    } else if (block.kind === 'image') {
      RichBlockImage({
        imgUrl: block.imgUrl,
        imgAlt: block.imgAlt,
        imgHref: block.imgHref,
        imgIndex: block.imgIndex,
        onTapImage: (idx: number) => {
          this.handleOpenImageAt(idx);
        },
        onTapLink: (url: string) => {
          this.onOpenLink(url);
        }
      })
    } else if (block.kind === 'code') {
      this.buildCodeBlock(block)
    } else if (block.kind === 'hr') {
      Divider()
        .strokeWidth(0.5)
        .color($r('app.color.border_subtle'))
        .margin({ top: 4, bottom: 4 })
    }
  }

  @Builder
  private buildQuoteLevel2(block: RichBlock) {
    Row() {
      Column({ space: 6 }) {
        ForEach(block.children, (child: RichBlock, cIdx: number) => {
          if (child.kind === 'quote') {
            Column({ space: 4 }) {
              ForEach(child.children, (deep: RichBlock, dIdx: number) => {
                this.buildLeafBlock(deep)
              }, (deep: RichBlock, dIdx: number) => `qd_${dIdx}_${deep.kind}_${deep.imgIndex}`)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding({ left: 8, top: 6, bottom: 6, right: 8 })
            .borderRadius(DesignTokens.RADIUS_XS)
            .backgroundColor($r('app.color.bg_surface'))
          } else {
            this.buildLeafBlock(child)
          }
        }, (child: RichBlock, cIdx: number) => `q2_${cIdx}_${child.kind}_${child.imgIndex}`)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 10, right: 10, top: 8, bottom: 8 })
      .backgroundColor($r('app.color.bg_surface'))
      .borderRadius(DesignTokens.RADIUS_XS)
      .border({
        width: { left: 2.5 },
        color: { left: this.session.accentStrongColor() }
      })
    }
    .width('100%')
  }

  @Builder
  private buildQuoteBlock(block: RichBlock) {
    Column({ space: 6 }) {
      ForEach(block.children, (child: RichBlock, cIdx: number) => {
        if (child.kind === 'quote') {
          this.buildQuoteLevel2(child)
        } else if (child.kind === 'list') {
          this.buildListBlock(child)
        } else {
          this.buildLeafBlock(child)
        }
      }, (child: RichBlock, cIdx: number) => `q1_${cIdx}_${child.kind}_${child.imgIndex}`)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: 10, right: 10, top: 8, bottom: 8 })
    .backgroundColor($r('app.color.bg_surface_muted'))
    .borderRadius(DesignTokens.RADIUS_SM)
    .border({
      width: { left: 3 },
      color: { left: this.session.accentStrongColor() }
    })
  }

  @Builder
  private buildListBlock(block: RichBlock) {
    Column({ space: 4 }) {
      ForEach(block.listItems, (itemBlocks: RichBlock[], liIdx: number) => {
        Row({ space: 6 }) {
          Text(this.bulletText(block.ordered, liIdx))
            .fontSize(this.baseFontSize)
            .fontColor($r('app.color.text_secondary'))
            .width(block.ordered ? 20 : 12)
            .textAlign(block.ordered ? TextAlign.End : TextAlign.Center)
            .lineHeight(this.lineHeightVp())
          Column({ space: 4 }) {
            ForEach(itemBlocks, (ib: RichBlock, ibIdx: number) => {
              this.buildLeafBlock(ib)
            }, (ib: RichBlock, ibIdx: number) => `li_${liIdx}_${ibIdx}_${ib.kind}_${ib.imgIndex}`)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
      }, (_itemBlocks: RichBlock[], liIdx: number) => `lrow_${liIdx}_${block.ordered ? 1 : 0}`)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    if (this.doc.blocks.length > 0) {
      Column({ space: 8 }) {
        ForEach(this.doc.blocks, (block: RichBlock, bIdx: number) => {
          if (block.kind === 'quote') {
            this.buildQuoteBlock(block)
          } else if (block.kind === 'list') {
            this.buildListBlock(block)
          } else {
            this.buildLeafBlock(block)
          }
        }, (block: RichBlock, bIdx: number) => `rb_${bIdx}_${block.kind}_${block.imgIndex}`)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    } else if (this.fallbackText.length > 0) {
      Text(this.fallbackText)
        .fontSize(this.baseFontSize)
        .fontColor(this.textColor)
        .lineHeight(this.lineHeightVp())
        .copyOption(CopyOptions.InApp)
    }
  }
}
