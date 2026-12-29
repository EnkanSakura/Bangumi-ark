import { HdsNavDestination, HdsNavDestinationTitleMode, HideMode } from '@kit.UIDesignKit';
import { ChannelMeta, RouteNames } from '../common/Constants';
import { DesignTokens } from '../common/DesignTokens';
import {
  BlogDetailRouteParam,
  BlogListRouteParam,
  ChannelBlogItem,
  ChannelDiscussItem,
  ChannelFeaturedItem,
  ChannelFriendActivityItem,
  ChannelRouteParam,
  ChannelTagItem,
  SubjectDetailRouteParam,
  TagBrowserRouteParam,
  TopicDetailRouteParam
} from '../model/BangumiModels';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { LongTakeTransitionManager } from '../utils/LongTakeTransition';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { ChannelViewModel } from '../viewmodel/ChannelViewModel';
import { BgmNetworkImage } from '../views/components/BgmNetworkImage';
import {
  BgmEmptyView,
  BgmErrorView,
  BgmImmersiveRefresh,
  BgmSectionLoading
} from '../views/components/CommonComponents';

@Builder
export function ChannelPageBuilder() {
  ChannelPage()
}

class ChannelBlogPairRow {
  readonly key: string;
  readonly items: ChannelBlogItem[];

  constructor(key: string, items: ChannelBlogItem[]) {
    this.key = key;
    this.items = items;
  }
}

class ChannelDiscussPairRow {
  readonly key: string;
  readonly items: ChannelDiscussItem[];

  constructor(key: string, items: ChannelDiscussItem[]) {
    this.key = key;
    this.items = items;
  }
}

@ComponentV2
struct ChannelPage {
  private navPathStack: NavPathStack = new NavPathStack();
  private scroller: Scroller = new Scroller();
  @Local session: AppSessionStore = AppSessionStore.getInstance();
  @Local vm: ChannelViewModel = new ChannelViewModel();

  private baseGridSidePadding(): number {
    const margin: number = DesignTokens.pageMargin(this.session.contentBreakpoint);
    const avail: number = this.session.contentWidthVp;
    if (avail > DesignTokens.CONTENT_MAX_WIDTH_GRID + margin * 2) {
      return Math.floor((avail - DesignTokens.CONTENT_MAX_WIDTH_GRID) / 2);
    }
    return margin;
  }

  private leftSidePadding(): number {
    return Math.max(this.baseGridSidePadding(), this.session.leftAvoidWidth);
  }

  private rightSidePadding(): number {
    return Math.max(this.baseGridSidePadding(), this.session.rightAvoidWidth);
  }

  private blogPairRows(): ChannelBlogPairRow[] {
    const list: ChannelBlogItem[] = this.vm.data.blogs.slice(0, 6);
    const rows: ChannelBlogPairRow[] = [];
    for (let i: number = 0; i < list.length; i += 2) {
      if (i + 1 < list.length) {
        const pair: ChannelBlogItem[] = [list[i], list[i + 1]];
        rows.push(new ChannelBlogPairRow(`cbp_${list[i].id}_${list[i + 1].id}`, pair));
      } else {
        const single: ChannelBlogItem[] = [list[i]];
        rows.push(new ChannelBlogPairRow(`cbp_${list[i].id}_solo`, single));
      }
    }
    return rows;
  }

  private discussPairRows(): ChannelDiscussPairRow[] {
    const list: ChannelDiscussItem[] = this.vm.data.discuss.slice(0, 12);
    const rows: ChannelDiscussPairRow[] = [];
    for (let i: number = 0; i < list.length; i += 2) {
      if (i + 1 < list.length) {
        const pair: ChannelDiscussItem[] = [list[i], list[i + 1]];
        rows.push(new ChannelDiscussPairRow(`cdp_${list[i].topicId}_${list[i + 1].topicId}`, pair));
      } else {
        const single: ChannelDiscussItem[] = [list[i]];
        rows.push(new ChannelDiscussPairRow(`cdp_${list[i].topicId}_solo`, single));
      }
    }
    return rows;
  }

  private openSubject(subjectId: number, titleHint: string, coverHint: string, cardId: string, radiusVp: number): void {
    if (subjectId <= 0) {
      return;
    }
    if (cardId.length > 0) {
      LongTakeTransitionManager.getInstance().captureCardRect(this.getUIContext(), cardId, radiusVp);
    }
    const param: SubjectDetailRouteParam = {
      subjectId: subjectId,
      titleHint: titleHint,
      coverHint: coverHint,
      sourceCardId: cardId
    };
    this.navPathStack.pushPathByName(RouteNames.SUBJECT_DETAIL, param);
  }

  private openTopic(item: ChannelDiscussItem): void {
    const param: TopicDetailRouteParam = {
      topicId: item.topicId,
      topicType: item.topicType,
      titleHint: item.title,
      sourceHint: item.subjectTitle,
      webUrl: item.webUrl
    };
    this.navPathStack.pushPathByName(RouteNames.TOPIC_DETAIL, param);
  }

  private openTag(tagName: string): void {
    const param: TagBrowserRouteParam = {
      channelSlug: this.vm.channelSlug,
      initialTag: tagName
    };
    this.navPathStack.pushPathByName(RouteNames.TAG_BROWSER, param);
  }

  private openMoreBlogs(): void {
    const param: BlogListRouteParam = {
      channelSlug: this.vm.channelSlug
    };
    this.navPathStack.pushPathByName(RouteNames.BLOG_LIST, param);
  }

  private openBlogDetail(blog: ChannelBlogItem): void {
    const param: BlogDetailRouteParam = {
      blogId: blog.id,
      titleHint: blog.title,
      authorHint: blog.authorName,
      subjectIdHint: blog.subjectId,
      subjectTitleHint: blog.subjectTitle,
      webUrl: blog.webUrl
    };
    this.navPathStack.pushPathByName(RouteNames.BLOG_DETAIL, param);
  }

  private openWebLogin(): void {
    this.navPathStack.pushPathByName(RouteNames.WEB_LOGIN, null);
  }

  @Builder
  private buildFeaturedCard(item: ChannelFeaturedItem, idx: number) {
    Column({ space: 6 }) {
      Stack({ alignContent: Alignment.TopStart }) {
        BgmNetworkImage({
          imgUrl: item.coverUrl,
          imgWidth: 106,
          imgHeight: 142,
          imgRadius: DesignTokens.RADIUS_SM,
          fallbackIcon: $r('sys.symbol.picture'),
          fallbackIconSize: 22
        })
        Text(`${idx + 1}`)
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .backgroundColor(idx < 3 ? this.session.accentColor() : '#AA222024')
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .borderRadius({ topLeft: DesignTokens.RADIUS_SM, bottomRight: 6 })
      }

      Text(item.name)
        .fontSize(this.session.settings.scaledFont(12))
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .lineHeight(16)
        .width(106)

      if (item.followText.length > 0) {
        Text(item.followText)
          .fontSize(10)
          .fontColor($r('app.color.text_tertiary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width(106)
      }
    }
    .width(106)
    .alignItems(HorizontalAlign.Start)
    .id(`chpage_rank_${this.vm.channelSlug}_${item.subjectId}`)
    .onClick(() => {
      this.openSubject(
        item.subjectId,
        item.name,
        item.coverUrl,
        `chpage_rank_${this.vm.channelSlug}_${item.subjectId}`,
        DesignTokens.RADIUS_SM
      );
    })
  }

  @Builder
  private buildRankSection() {
    Column({ space: 6 }) {
      Row({ space: 8 }) {
        Text('注目榜')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text(`${this.vm.channelTitle} · 近 30 日关注热度`)
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
        Blank()
      }
      .width('100%')
      .padding({ left: this.leftSidePadding(), right: this.rightSidePadding(), top: 0, bottom: 2 })
      .alignItems(VerticalAlign.Bottom)

      if (this.vm.isLoading && this.vm.data.rank.length === 0) {
        BgmSectionLoading({ message: '加载注目榜…', minHeight: 140 })
      } else if (this.vm.data.rank.length > 0) {
        List({ space: 10 }) {
          ForEach(this.vm.data.rank, (item: ChannelFeaturedItem, idx: number) => {
            ListItem() {
              this.buildFeaturedCard(item, idx)
            }
          }, (item: ChannelFeaturedItem) => `cr_${item.subjectId}`)
        }
        .listDirection(Axis.Horizontal)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .contentStartOffset(this.leftSidePadding())
        .contentEndOffset(this.rightSidePadding())
        .width('100%')
        .height(202)
      } else {
        Text('暂无注目榜数据')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .padding({ left: this.leftSidePadding(), bottom: 10 })
      }
    }
    .width('100%')
    .padding({ top: 0, bottom: 6 })
    .backgroundColor(Color.Transparent)
  }

  @Builder
  private buildFriendsSection() {
    Column({ space: 6 }) {
      Row({ space: 8 }) {
        Column({ space: 2 }) {
          Text('好友最近关注')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text(this.vm.data.friendsFromFallback
            ? '未绑定网页 Cookie，当前展示同频道全站近期收藏兜底'
            : (this.session.hasWebCookie ? '已通过网页 Cookie 同步好友动态' : '需要同步 bgm.tv 网页登录 Cookie'))
            .fontSize(11)
            .fontColor($r('app.color.text_tertiary'))
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        if (!this.session.hasWebCookie) {
          Button('登录同步', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
            .height(30)
            .fontSize(12)
            .padding({ left: 12, right: 12 })
            .onClick(() => {
              this.openWebLogin();
            })
        }
      }
      .width('100%')
      .padding({ left: this.leftSidePadding(), right: this.rightSidePadding(), top: 4, bottom: 2 })
      .alignItems(VerticalAlign.Center)

      if (this.vm.isLoading && this.vm.data.friends.length === 0) {
        BgmSectionLoading({ message: '加载好友动态…', minHeight: 112 })
      } else if (this.vm.data.friends.length > 0) {
        List({ space: 10 }) {
          ForEach(this.vm.data.friends, (item: ChannelFriendActivityItem, idx: number) => {
            ListItem() {
              Column({ space: 5 }) {
                BgmNetworkImage({
                  imgUrl: item.coverUrl,
                  imgWidth: 78,
                  imgHeight: 106,
                  imgRadius: DesignTokens.RADIUS_XS,
                  fallbackIcon: $r('sys.symbol.picture'),
                  fallbackIconSize: 18
                })
                Text(item.userName.length > 0 ? item.userName : '成员')
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.session.accentStrongColor())
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width(78)
                Text(item.subjectName.length > 0 ? item.subjectName : `#${item.subjectId}`)
                  .fontSize(11)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width(78)
              }
              .width(78)
              .alignItems(HorizontalAlign.Start)
              .id(`chpage_fr_${idx}_${item.subjectId}`)
              .onClick(() => {
                this.openSubject(item.subjectId, item.subjectName, item.coverUrl, `chpage_fr_${idx}_${item.subjectId}`, DesignTokens.RADIUS_XS);
              })
            }
          }, (item: ChannelFriendActivityItem, idx: number) => `cf_${idx}_${item.subjectId}_${item.userId}`)
        }
        .listDirection(Axis.Horizontal)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .contentStartOffset(this.leftSidePadding())
        .contentEndOffset(this.rightSidePadding())
        .width('100%')
        .height(152)
      } else {
        Column({ space: 10 }) {
          Text('暂无好友关注动态，登录 bgm.tv 网页同步 Cookie 即可拉取真实好友动态。')
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .lineHeight(18)
          Button('前往网页登录同步 Cookie', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .height(34)
            .fontSize(12)
            .padding({ left: 16, right: 16 })
            .onClick(() => {
              this.openWebLogin();
            })
        }
        .width('100%')
        .padding({ left: this.leftSidePadding(), right: this.rightSidePadding(), top: 6, bottom: 8 })
        .alignItems(HorizontalAlign.Start)
      }
    }
    .width('100%')
    .padding({ top: 4, bottom: 6 })
    .backgroundColor(Color.Transparent)
  }

  @Builder
  private buildBlogRowInner(blog: ChannelBlogItem) {
    Row({ space: 12 }) {
      if (blog.coverUrl.length > 0) {
        BgmNetworkImage({
          imgUrl: blog.coverUrl,
          imgWidth: 58,
          imgHeight: 78,
          imgRadius: DesignTokens.RADIUS_XS,
          fallbackIcon: $r('sys.symbol.doc_text'),
          fallbackIconSize: 18
        })
      }
      Column({ space: 5 }) {
        Text(blog.title)
          .fontSize(this.session.settings.scaledFont(14))
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (blog.summary.length > 0) {
          Text(blog.summary)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .lineHeight(17)
        }
        Row({ space: 6 }) {
          if (blog.authorName.length > 0) {
            Text(blog.authorName)
              .fontSize(11)
              .fontColor(this.session.accentStrongColor())
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .constraintSize({ maxWidth: this.session.isContentWide() ? 150 : 100 })
          }
          if (blog.subjectTitle.length > 0) {
            Text(`· ${blog.subjectTitle}`)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          } else {
            Blank()
          }
          if (blog.replyText.length > 0) {
            Text(blog.replyText)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(1)
              .flexShrink(0)
          }
        }
        .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
  }

  @Builder
  private buildBlogRow(blog: ChannelBlogItem) {
    Column() {
      this.buildBlogRowInner(blog)
    }
    .width('100%')
    .padding({ left: this.leftSidePadding(), right: this.rightSidePadding(), top: 10, bottom: 10 })
    .onClick(() => {
      if (blog.id.length > 0) {
        this.openBlogDetail(blog);
      } else if (blog.subjectId > 0) {
        this.openSubject(blog.subjectId, blog.subjectTitle, blog.coverUrl, '', DesignTokens.RADIUS_MD);
      }
    })
  }

  @Builder
  private buildBlogCard(blog: ChannelBlogItem) {
    Column() {
      this.buildBlogRowInner(blog)
    }
    .width('100%')
    .padding(this.session.settings.cardPadding())
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
    .onClick(() => {
      if (blog.id.length > 0) {
        this.openBlogDetail(blog);
      } else if (blog.subjectId > 0) {
        this.openSubject(blog.subjectId, blog.subjectTitle, blog.coverUrl, '', DesignTokens.RADIUS_MD);
      }
    })
  }

  @Builder
  private buildBlogsSection() {
    Column({ space: 4 }) {
      Row() {
        Text('最新日志')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Blank()
        Button('更多日志', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.TEXTUAL })
          .height(28)
          .fontSize(12)
          .fontColor(this.session.accentStrongColor())
          .onClick(() => {
            this.openMoreBlogs();
          })
      }
      .width('100%')
      .padding({ left: this.leftSidePadding(), right: this.rightSidePadding(), top: 4, bottom: 2 })
      .alignItems(VerticalAlign.Bottom)

      if (this.vm.isLoading && this.vm.data.blogs.length === 0) {
        BgmSectionLoading({ message: '加载最新日志…', minHeight: 96 })
      } else if (this.vm.data.blogs.length === 0) {
        Text('暂无最新日志')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .padding({ left: this.leftSidePadding(), bottom: 8 })
      } else if (this.session.isContentWide()) {
        Column({ space: 10 }) {
          ForEach(this.blogPairRows(), (pair: ChannelBlogPairRow) => {
            Row({ space: 12 }) {
              Column() {
                this.buildBlogCard(pair.items[0])
              }
              .layoutWeight(1)

              if (pair.items.length > 1) {
                Column() {
                  this.buildBlogCard(pair.items[1])
                }
                .layoutWeight(1)
              } else {
                Blank().layoutWeight(1)
              }
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)
          }, (pair: ChannelBlogPairRow) => pair.key)
        }
        .width('100%')
        .padding({ left: this.leftSidePadding(), right: this.rightSidePadding(), top: 4, bottom: 4 })
      } else {
        ForEach(this.vm.data.blogs.slice(0, 6), (blog: ChannelBlogItem, idx: number) => {
          Column() {
            this.buildBlogRow(blog)
            if (idx < Math.min(this.vm.data.blogs.length, 6) - 1) {
              Divider()
                .strokeWidth(0.5)
                .color($r('app.color.border_subtle'))
                .margin({ left: this.leftSidePadding(), right: this.rightSidePadding() })
            }
          }
        }, (blog: ChannelBlogItem) => `cb_${blog.id}`)
      }
    }
    .width('100%')
    .padding({ top: 4, bottom: 6 })
    .backgroundColor(Color.Transparent)
  }

  @Builder
  private buildDiscussRowInner(item: ChannelDiscussItem) {
    Row({ space: 10 }) {
      Column({ space: 4 }) {
        Text(item.title)
          .fontSize(this.session.settings.scaledFont(14))
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Row({ space: 6 }) {
          if (item.subjectTitle.length > 0) {
            Text(item.subjectTitle)
              .fontSize(11)
              .fontColor($r('app.color.bgm_blue'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .constraintSize({ maxWidth: this.session.isContentWide() ? 220 : 140 })
          }
          if (item.userName.length > 0) {
            Text(item.subjectTitle.length > 0 ? `· ${item.userName}` : item.userName)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          } else {
            Blank()
          }
          if (item.timeText.length > 0) {
            Text(item.timeText)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(1)
              .flexShrink(0)
          }
        }
        .width('100%')
        .clip(true)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Text(`+${item.replyCount}`)
        .fontSize(11)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.session.accentStrongColor())
        .backgroundColor(this.session.accentSoftColor())
        .padding({ left: 7, right: 7, top: 3, bottom: 3 })
        .borderRadius(DesignTokens.RADIUS_PILL)
        .flexShrink(0)
    }
    .width('100%')
  }

  @Builder
  private buildDiscussCard(item: ChannelDiscussItem) {
    Column() {
      this.buildDiscussRowInner(item)
    }
    .width('100%')
    .padding(this.session.settings.cardPadding())
    .backgroundColor($r('app.color.bg_surface'))
    .borderRadius(DesignTokens.RADIUS_MD)
    .onClick(() => {
      this.openTopic(item);
    })
  }

  @Builder
  private buildDiscussSection() {
    Column({ space: 4 }) {
      Row({ space: 8 }) {
        Text('最新帖子')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text(`${this.vm.channelTitle}条目讨论`)
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
        Blank()
      }
      .width('100%')
      .padding({ left: this.leftSidePadding(), right: this.rightSidePadding(), top: 4, bottom: 2 })
      .alignItems(VerticalAlign.Bottom)

      if (this.vm.isLoading && this.vm.data.discuss.length === 0) {
        BgmSectionLoading({ message: '加载最新帖子…', minHeight: 96 })
      } else if (this.vm.data.discuss.length === 0) {
        Text('暂无最新帖子')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .padding({ left: this.leftSidePadding(), bottom: 8 })
      } else if (this.session.isContentWide()) {
        Column({ space: 10 }) {
          ForEach(this.discussPairRows(), (pair: ChannelDiscussPairRow) => {
            Row({ space: 12 }) {
              Column() {
                this.buildDiscussCard(pair.items[0])
              }
              .layoutWeight(1)

              if (pair.items.length > 1) {
                Column() {
                  this.buildDiscussCard(pair.items[1])
                }
                .layoutWeight(1)
              } else {
                Blank().layoutWeight(1)
              }
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)
          }, (pair: ChannelDiscussPairRow) => pair.key)
        }
        .width('100%')
        .padding({ left: this.leftSidePadding(), right: this.rightSidePadding(), top: 4, bottom: 4 })
      } else {
        ForEach(this.vm.data.discuss.slice(0, 12), (item: ChannelDiscussItem, idx: number) => {
          Column() {
            Column() {
              this.buildDiscussRowInner(item)
            }
            .width('100%')
            .padding({ left: this.leftSidePadding(), right: this.rightSidePadding(), top: 10, bottom: 10 })
            .onClick(() => {
              this.openTopic(item);
            })

            if (idx < Math.min(this.vm.data.discuss.length, 12) - 1) {
              Divider()
                .strokeWidth(0.5)
                .color($r('app.color.border_subtle'))
                .margin({ left: this.leftSidePadding(), right: this.rightSidePadding() })
            }
          }
        }, (item: ChannelDiscussItem) => `cd_${item.topicId}`)
      }
    }
    .width('100%')
    .padding({ top: 4, bottom: 6 })
    .backgroundColor(Color.Transparent)
  }

  @Builder
  private buildTagsSection() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Text('标签')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text('点击按标签浏览条目')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
        Blank()
      }
      .width('100%')
      .padding({ left: this.leftSidePadding(), right: this.rightSidePadding(), top: 4, bottom: 2 })
      .alignItems(VerticalAlign.Bottom)

      if (this.vm.isLoading && this.vm.data.tags.length === 0) {
        BgmSectionLoading({ message: '加载标签…', minHeight: 72 })
      } else if (this.vm.data.tags.length === 0) {
        Text('暂无热门标签')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .padding({ left: this.leftSidePadding(), bottom: 8 })
      } else {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.vm.data.tags, (tag: ChannelTagItem) => {
            Button(tag.name, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
              .height(32)
              .fontSize(12)
              .fontColor($r('app.color.text_primary'))
              .backgroundColor($r('app.color.bg_surface'))
              .padding({ left: 12, right: 12 })
              .margin({ right: 8, bottom: 8 })
              .onClick(() => {
                this.openTag(tag.name);
              })
          }, (tag: ChannelTagItem) => `ctag_${tag.name}`)
        }
        .width('100%')
        .padding({ left: this.leftSidePadding(), right: this.rightSidePadding(), bottom: 6 })
      }
    }
    .width('100%')
    .padding({ top: 4, bottom: 6 })
    .backgroundColor(Color.Transparent)
  }

  build() {
    HdsNavDestination() {
      BgmImmersiveRefresh({
        refreshing: this.vm.isRefreshing,
        topOffset: ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, false),
        onRefresh: () => {
          this.vm.refresh();
        }
      }) {
        List({ space: this.session.settings.listSpace(), scroller: this.scroller }) {
          ListItem() {
            Column()
              .width('100%')
              .height(Math.max(0, ImmersiveHelper.titleBarTotalHeight(this.session.topAvoidHeight, false) + 4 - this.session.settings.listSpace()))
          }

          if (this.vm.errorMessage.length > 0 && this.vm.data.rank.length === 0 && this.vm.data.blogs.length === 0) {
            ListItem() {
              BgmErrorView({
                message: this.vm.errorMessage,
                onRetry: () => {
                  this.vm.load(this.vm.channelSlug, true);
                }
              })
            }
          }

          if (this.session.settings.showChannelRank) {
            ListItem() {
              this.buildRankSection()
            }
          }

          if (this.session.settings.showChannelFriends) {
            ListItem() {
              this.buildFriendsSection()
            }
          }

          if (this.session.settings.showChannelBlogs) {
            ListItem() {
              this.buildBlogsSection()
            }
          }

          if (this.session.settings.showChannelTopics) {
            ListItem() {
              this.buildDiscussSection()
            }
          }

          if (this.session.settings.showChannelTags) {
            ListItem() {
              this.buildTagsSection()
            }
          }

          if (!this.session.settings.showChannelRank &&
            !this.session.settings.showChannelFriends &&
            !this.session.settings.showChannelBlogs &&
            !this.session.settings.showChannelTopics &&
            !this.session.settings.showChannelTags) {
            ListItem() {
              BgmEmptyView({
                title: '频道模块已全部隐藏',
                subtitle: '请前往「应用设置 → 发现与频道」开启需要展示的板块'
              })
            }
          }
        }
        .width('100%')
        .height('100%')
        .clip(false)
        .contentEndOffset(DesignTokens.pageContentEndOffset(this.session.bottomAvoidHeight))
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      }
    }
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: false,
      avoidLayoutSafeArea: true,
      style: ImmersiveHelper.buildTitleBarStyle(this.session.settings.materialStyle),
      content: {
        title: {
          mainTitle: `${this.vm.channelTitle}频道`,
          subTitle: '注目榜 · 好友关注 · 日志 · 帖子 · 标签'
        }
      }
    })
    .dynamicHideTitleBar({
      hideTitleArea: this.session.settings.autoHideBarsOnScroll,
      hideBottomBuilder: false,
      hideStatusBar: false,
      mode: HideMode.SCROLL_UP,
      hideOffset: 0,
      hideRatio: 1.0
    })
    .bindToScrollable([this.scroller])
    .withTheme({ enableThemeColorMode: true })
    .backgroundColor($r('app.color.bg_canvas'))
    .onReady((ctx: NavDestinationContext) => {
      this.navPathStack = ctx.pathStack;
      const param: ChannelRouteParam | null | undefined = ctx.pathInfo.param as ChannelRouteParam | null | undefined;
      const slug: string = param !== null && param !== undefined && ChannelMeta.isValidSlug(param.channelSlug)
        ? param.channelSlug
        : 'anime';
      this.vm.load(slug);
    })
  }
}
