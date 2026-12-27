import { ApiConstants } from '../../common/Constants';
import { DesignTokens } from '../../common/DesignTokens';
import { AppSessionStore } from '../../viewmodel/AppSessionStore';

@ComponentV2
export struct AuthSheetContent {
  @Event onClose: () => void = () => {};
  @Event onAuthChanged: (message: string) => void = () => {};

  @Local session: AppSessionStore = AppSessionStore.getInstance();
  @Local tokenInput: string = '';
  @Local isSubmitting: boolean = false;
  @Local errorTip: string = '';

  private async handleBindToken(): Promise<void> {
    this.isSubmitting = true;
    this.errorTip = '';
    const errMsg: string = await this.session.loginWithToken(this.tokenInput);
    this.isSubmitting = false;
    if (errMsg.length > 0) {
      this.errorTip = errMsg;
      return;
    }
    this.tokenInput = '';
    this.onAuthChanged(`欢迎回来，${this.session.currentUser.displayName()}`);
    this.onClose();
  }

  private async handleLogout(): Promise<void> {
    await this.session.logout();
    this.onAuthChanged('已退出登录，切换回本地追番模式');
    this.onClose();
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Row() {
          Column({ space: 3 }) {
            Text(this.session.isLoggedIn ? 'Bangumi 账号已绑定' : '绑定 Bangumi Access Token')
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Text('同步云端在看进度、评分与个人时光机')
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
          }
          .alignItems(HorizontalAlign.Start)

          Blank()

          Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
            SymbolGlyph($r('sys.symbol.xmark'))
              .fontSize(16)
              .fontColor([$r('app.color.text_secondary')])
          }
          .width(34)
          .height(34)
          .onClick(() => {
            this.onClose();
          })
        }
        .width('100%')

        if (this.session.isLoggedIn) {
          Row({ space: 12 }) {
            if (this.session.currentUser.avatarUrl.length > 0) {
              Image(this.session.currentUser.avatarUrl)
                .width(52)
                .height(52)
                .borderRadius(26)
                .objectFit(ImageFit.Cover)
            } else {
              Image($r('app.media.icon'))
                .width(52)
                .height(52)
                .borderRadius(14)
                .objectFit(ImageFit.Cover)
            }

            Column({ space: 4 }) {
              Text(this.session.currentUser.displayName())
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Text(`@${this.session.currentUser.username} · UID ${this.session.currentUser.id}`)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
          }
          .width('100%')
          .padding(14)
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_MD)

          Button('退出当前账号', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL, role: ButtonRole.ERROR })
            .width('100%')
            .height(44)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .onClick(() => {
              this.handleLogout();
            })
        } else {
          Column({ space: 8 }) {
            Text('获取方式')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
            Text(`1. 在浏览器登录 Bangumi 后打开 ${ApiConstants.TOKEN_PORTAL_URL}`)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .lineHeight(18)
            Text('2. 创建一个 Personal Access Token 并粘贴至下方，仅安全保存在本机沙箱存储。')
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .lineHeight(18)
          }
          .width('100%')
          .padding(12)
          .backgroundColor($r('app.color.bg_surface_muted'))
          .borderRadius(DesignTokens.RADIUS_SM)
          .alignItems(HorizontalAlign.Start)

          TextInput({ placeholder: '粘贴你的 Bangumi Personal Access Token', text: this.tokenInput })
            .width('100%')
            .height(46)
            .fontSize(14)
            .fontColor($r('app.color.text_primary'))
            .placeholderColor($r('app.color.text_tertiary'))
            .backgroundColor($r('app.color.bg_surface_muted'))
            .borderRadius(DesignTokens.RADIUS_SM)
            .type(InputType.Password)
            .onChange((val: string) => {
              this.tokenInput = val;
              this.errorTip = '';
            })

          if (this.errorTip.length > 0) {
            Text(this.errorTip)
              .fontSize(12)
              .fontColor($r('app.color.brand_pink_strong'))
              .width('100%')
          }

          Button(this.isSubmitting ? '正在验证 Token…' : '验证并绑定', {
            type: ButtonType.Capsule,
            buttonStyle: ButtonStyleMode.EMPHASIZED
          })
            .width('100%')
            .height(44)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .enabled(!this.isSubmitting && this.tokenInput.trim().length > 0)
            .onClick(() => {
              this.handleBindToken();
            })
        }
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 18, bottom: 28 })
    }
    .width('100%')
  }
}
