import { webview } from '@kit.ArkWeb';
import { HdsNavDestination, HdsNavDestinationTitleMode } from '@kit.UIDesignKit';
import { DesignTokens } from '../common/DesignTokens';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { AppSessionStore } from '../viewmodel/AppSessionStore';

@Builder
export function WebLoginPageBuilder() {
  WebLoginPage()
}

@ComponentV2
struct WebLoginPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private webController: webview.WebviewController = new webview.WebviewController();
  @Local session: AppSessionStore = AppSessionStore.getInstance();
  @Local currentUrl: string = '';
  @Local statusMessage: string = '登录后点击上方「同步 Cookie」，即可拉取频道页好友关注与时间胶囊好友动态';
  @Local isLoading: boolean = true;

  private loginUrl(): string {
    return `${this.session.settings.webBaseUrl()}/login`;
  }

  private showToast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2200 });
    } catch (e) {
      // Ignore toast failure
    }
  }

  private async syncCookieFromWebView(): Promise<void> {
    try {
      const base: string = this.session.settings.webBaseUrl();
      const rawCookie: string = webview.WebCookieManager.fetchCookieSync(base);
      if (rawCookie.trim().length === 0) {
        this.statusMessage = '未检测到有效 Cookie，请先完成 Bangumi 网页登录';
        this.showToast('未检测到登录 Cookie');
        return;
      }
      await this.session.saveWebCookie(rawCookie);
      this.statusMessage = 'Cookie 已安全同步至本地 Preferences，返回频道页或时间胶囊刷新即可查看好友动态';
      this.showToast('网页 Cookie 同步成功');
    } catch (e) {
      this.statusMessage = '读取 Cookie 失败，请稍后重试';
      this.showToast('读取 Cookie 失败');
    }
  }

  private async clearAllCookies(): Promise<void> {
    try {
      webview.WebCookieManager.clearAllCookiesSync();
    } catch (e) {
      // Ignore
    }
    await this.session.clearWebCookie();
    this.statusMessage = '已清除本地与内置网页的 Bangumi 登录 Cookie';
    this.showToast('已清除网页 Cookie');
  }

  build() {
    HdsNavDestination() {
      Column({ space: 0 }) {
        Column({ space: 8 }) {
          Text(this.statusMessage)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .lineHeight(17)
            .width('100%')

          Row({ space: 10 }) {
            Button('同步当前 Cookie', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
              .layoutWeight(1)
              .height(36)
              .fontSize(13)
              .backgroundColor(this.session.accentColor())
              .onClick(() => {
                this.syncCookieFromWebView();
              })

            Button('清除 Cookie', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
              .height(36)
              .fontSize(13)
              .padding({ left: 16, right: 16 })
              .onClick(() => {
                this.clearAllCookies();
              })
          }
          .width('100%')
        }
        .width('100%')
        .padding({ left: DesignTokens.SPACE_LG, right: DesignTokens.SPACE_LG, top: 10, bottom: 10 })
        .backgroundColor($r('app.color.bg_surface'))

        if (this.isLoading) {
          Progress({ value: 0, total: 100, type: ProgressType.Linear })
            .width('100%')
            .color(this.session.accentColor())
            .style({ strokeWidth: 2 })
        }

        Web({ src: this.loginUrl(), controller: this.webController })
          .javaScriptAccess(true)
          .domStorageAccess(true)
          .mixedMode(MixedMode.None)
          .onPageBegin((evt) => {
            this.isLoading = true;
            this.currentUrl = evt.url;
          })
          .onPageEnd((evt) => {
            this.isLoading = false;
            this.currentUrl = evt.url;
            if (evt.url.includes('/login') === false && (evt.url.includes('bgm.tv') || evt.url.includes('bangumi.tv'))) {
              this.statusMessage = '检测到页面跳转，可点击「同步当前 Cookie」保存登录态';
            }
          })
          .layoutWeight(1)
          .width('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_canvas'))
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: true,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: '网页登录同步 Cookie',
          subTitle: this.session.hasWebCookie ? '当前已同步 Cookie' : '用于频道页好友关注与时间胶囊好友动态'
        }
      }
    })
    .withTheme({ enableThemeColorMode: true })
    .backgroundColor($r('app.color.bg_canvas'))
    .onReady((ctx: NavDestinationContext) => {
      this.navPathStack = ctx.pathStack;
    })
  }
}
