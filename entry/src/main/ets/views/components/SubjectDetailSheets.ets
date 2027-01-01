import { DesignTokens } from '../../common/DesignTokens';
import {
  BlogDetailData,
  TopicDetailData,
  TopicReplyItem
} from '../../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../../model/BangumiRepository';
import { ImmersiveHelper } from '../../utils/ImmersiveHelper';
import { ResponseCacheStore } from '../../utils/ResponseCacheStore';
import { TimeFormatHelper } from '../../utils/TimeFormatHelper';
import { AppSessionStore } from '../../viewmodel/AppSessionStore';
import { BgmNetworkImage } from './BgmNetworkImage';
import { BgmReactionsBar, BgmRichContentView } from './BgmRichContentView';
import { ImageViewer, ImageViewerItem } from './ImageViewer';
import {
  BgmEmptyView,
  BgmErrorView,
  BgmSectionLoading
} from './CommonComponents';

/**
 * Reusable full-content blog reader rendered inside SubjectDetailPage bindSheets
 * (both direct blog tap sheet and pushed NavDestination inside the blogs list sheet).
 */
@ComponentV2
export struct SubjectBlogSheetContent {
  @Param blogId: string = '';
  @Param titleHint: string = '日志详情';
  @Param authorHint: string = '';
  @Event onOpenLink: (url: string) => void = (_url: string) => {};
  @Local session: AppSessionStore = AppSessionStore.getInstance();
  @Local detail: BlogDetailData = new BlogDetailData();
  @Local isLoading: boolean = false;
  @Local errorMessage: string = '';
  @Local showImageViewer: boolean = false;
  @Local viewerImages: ImageViewerItem[] = [];
  @Local viewerInitialIndex: number = 0;
  private loadSeq: number = 0;

  @Builder
  private buildImageViewerModal() {
    ImageViewer({
      images: this.viewerImages,
      initialIndex: this.viewerInitialIndex,
      onClose: () => {
        this.showImageViewer = false;
      }
    })
  }

  private openViewer(items: ImageViewerItem[], index: number): void {
    if (items.length === 0) {
      return;
    }
    this.viewerImages = items;
    this.viewerInitialIndex = index;
    this.showImageViewer = true;
  }

  private hasBodyContent(): boolean {
    return this.detail.content.length > 0 || (this.detail.contentHtml ?? '').length > 0;
  }

  aboutToAppear(): void {
    if (this.blogId.length > 0) {
      this.loadBlog(this.blogId);
    }
  }

  @Monitor('blogId')
  onBlogIdChanged(): void {
    if (this.blogId.length > 0) {
      this.loadBlog(this.blogId);
    }
  }

  private async loadBlog(id: string): Promise<void> {
    this.loadSeq = this.loadSeq + 1;
    const seq: number = this.loadSeq;
    const cacheKey: string = `blog_detail_${id}`;
    const cached: BlogDetailData | null = await BangumiRepository.loadCachedJsonAsync<BlogDetailData>(cacheKey);
    const hasCache: boolean = cached !== null &&
      ((cached.content ?? '').length > 0 || (cached.contentHtml ?? '').length > 0 || (cached.title ?? '').length > 0);
    const hasRichCache: boolean = cached !== null && cached.contentHtml !== undefined;
    if (hasCache && cached !== null) {
      this.detail = cached;
      this.isLoading = false;
      if (hasRichCache && ImmersiveHelper.shouldSkipBackgroundRefresh(
        true,
        this.session.settings.wifiOnlySilentRefresh,
        this.session.settings.cacheFreshMinutes,
        await ResponseCacheStore.getEntryAgeMinutesAsync(cacheKey)
      )) {
        return;
      }
    } else {
      const placeholder: BlogDetailData = new BlogDetailData();
      placeholder.id = id;
      placeholder.title = this.titleHint;
      placeholder.authorName = this.authorHint;
      this.detail = placeholder;
      this.isLoading = true;
    }
    this.errorMessage = '';
    const res: RepoResponse<BlogDetailData | null> = await BangumiRepository.fetchBlogDetail(id, this.session.webCookie);
    if (seq !== this.loadSeq) {
      return;
    }
    if (res.ok && res.data !== null) {
      this.detail = res.data;
    } else if (!this.hasBodyContent()) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
  }

  @Builder
  private buildReplyRow(reply: TopicReplyItem) {
    Row({ space: DesignTokens.SPACE_SM_XS + 4 }) {
      if (reply.isSubReply) {
        Column().width(20)
      }
      BgmNetworkImage({
        imgUrl: reply.avatarUrl,
        imgWidth: reply.isSubReply ? 26 : 32,
        imgHeight: reply.isSubReply ? 26 : 32,
        imgRadius: reply.isSubReply ? 13 : 16,
        fallbackIcon: $r('sys.symbol.person_fill'),
        fallbackIconSize: 14
      })
      Column({ space: DesignTokens.SPACE_XS }) {
        Row({ space: DesignTokens.SPACE_SM_XS }) {
          Text(reply.authorName.length > 0 ? reply.authorName : '班友')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.session.accentStrongColor())
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          if (reply.floorText.length > 0) {
            Text(reply.floorText)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .flexShrink(0)
          }
          if (reply.timeText.length > 0) {
            Text(TimeFormatHelper.formatDisplayTime(reply.timeText, this.session.settings.timeDisplayMode))
              .fontSize(10)
              .fontColor($r('app.color.text_tertiary'))
              .flexShrink(0)
          }
        }
        .width('100%')

        BgmRichContentView({
          contentHtml: reply.contentHtml ?? '',
          fallbackText: reply.content,
          baseFontSize: this.session.settings.scaledReaderFont(13),
          lineHeightRatio: 1.55,
          textColor: $r('app.color.text_primary'),
          onOpenLink: (url: string) => {
            this.onOpenLink(url);
          },
          onOpenImages: (items: ImageViewerItem[], idx: number) => {
            this.openViewer(items, idx);
          }
        })

        if ((reply.reactions ?? []).length > 0) {
          BgmReactionsBar({ reactions: reply.reactions ?? [] })
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({
      left: DesignTokens.SPACE_XL,
      right: DesignTokens.SPACE_XL,
      top: DesignTokens.SPACE_MD_SM,
      bottom: DesignTokens.SPACE_MD_SM
    })
    .alignItems(VerticalAlign.Top)
  }

  build() {
    List({ space: 0 }) {
      ListItem() {
        Column({ space: DesignTokens.SPACE_MD }) {
          Text(this.detail.title.length > 0 ? this.detail.title : this.titleHint)
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .lineHeight(25)

          Row({ space: DesignTokens.SPACE_MD_SM }) {
            BgmNetworkImage({
              imgUrl: this.detail.authorAvatar,
              imgWidth: 32,
              imgHeight: 32,
              imgRadius: 16,
              fallbackIcon: $r('sys.symbol.person_fill'),
              fallbackIconSize: 16
            })
            Column({ space: DesignTokens.SPACE_XXS }) {
              Text(this.detail.authorName.length > 0 ? this.detail.authorName : this.authorHint)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.session.accentStrongColor())
              if (this.detail.createdAt.length > 0) {
                Text(TimeFormatHelper.formatDisplayTime(this.detail.createdAt, this.session.settings.timeDisplayMode))
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
              }
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')

          Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

          if (this.isLoading && !this.hasBodyContent()) {
            BgmSectionLoading({ message: '加载日志正文…', minHeight: 120 })
          } else if (this.errorMessage.length > 0 && !this.hasBodyContent()) {
            BgmErrorView({
              message: this.errorMessage,
              onRetry: () => {
                this.loadBlog(this.blogId);
              }
            })
          } else if (this.hasBodyContent()) {
            BgmRichContentView({
              contentHtml: this.detail.contentHtml ?? '',
              fallbackText: this.detail.content,
              baseFontSize: this.session.settings.scaledReaderFont(15),
              lineHeightRatio: 1.65,
              textColor: $r('app.color.text_primary'),
              onOpenLink: (url: string) => {
                this.onOpenLink(url);
              },
              onOpenImages: (items: ImageViewerItem[], idx: number) => {
                this.openViewer(items, idx);
              }
            })
          } else {
            Text('暂无正文内容')
              .fontSize(this.session.settings.scaledReaderFont(15))
              .fontColor($r('app.color.text_tertiary'))
              .lineHeight(Math.round(this.session.settings.scaledReaderFont(15) * 1.65))
          }

          if ((this.detail.reactions ?? []).length > 0) {
            BgmReactionsBar({ reactions: this.detail.reactions ?? [] })
          }
        }
        .width('100%')
        .padding({
          left: DesignTokens.SPACE_XL,
          right: DesignTokens.SPACE_XL,
          top: DesignTokens.SPACE_MD,
          bottom: DesignTokens.SPACE_LG
        })
        .alignItems(HorizontalAlign.Start)
      }

      ListItem() {
        Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))
          .margin({ left: DesignTokens.SPACE_XL, right: DesignTokens.SPACE_XL })
      }

      ListItem() {
        Text(this.detail.replies.length > 0 ? `全部回复 (${this.detail.replies.length})` : '回复')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_secondary'))
          .padding({
            left: DesignTokens.SPACE_XL,
            right: DesignTokens.SPACE_XL,
            top: DesignTokens.SPACE_MD,
            bottom: DesignTokens.SPACE_XS
          })
      }

      if (this.isLoading && this.detail.replies.length === 0) {
        ListItem() {
          BgmSectionLoading({ message: '加载回复楼层…', minHeight: 64 })
        }
      } else if (this.detail.replies.length === 0) {
        ListItem() {
          BgmEmptyView({ title: '暂无公开回复', subtitle: '' })
        }
      } else {
        ForEach(this.detail.replies, (reply: TopicReplyItem, idx: number) => {
          ListItem() {
            Column() {
              this.buildReplyRow(reply)
              if (idx < this.detail.replies.length - 1) {
                Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))
                  .margin({ left: DesignTokens.SPACE_XL, right: DesignTokens.SPACE_XL })
              }
            }
            .width('100%')
          }
        }, (reply: TopicReplyItem) => `sblog_rep_${reply.postId}`)
      }
    }
    .width('100%')
    .height('100%')
    .cachedCount(6, true)
    .contentEndOffset(DesignTokens.PAGE_MARGIN_BOTTOM + 12)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
    .bindContentCover($$this.showImageViewer, this.buildImageViewerModal(), {
      modalTransition: ModalTransition.ALPHA
    })
  }
}

/**
 * Reusable full-content topic reader rendered inside SubjectDetailPage bindSheets
 * (both direct topic tap sheet and pushed NavDestination inside the topics list sheet).
 */
@ComponentV2
export struct SubjectTopicSheetContent {
  @Param topicId: string = '';
  @Param topicType: string = 'subject';
  @Param titleHint: string = '帖子详情';
  @Param sourceHint: string = '';
  @Param webUrl: string = '';
  @Event onOpenLink: (url: string) => void = (_url: string) => {};
  @Local session: AppSessionStore = AppSessionStore.getInstance();
  @Local detail: TopicDetailData = new TopicDetailData();
  @Local isLoading: boolean = false;
  @Local errorMessage: string = '';
  @Local showImageViewer: boolean = false;
  @Local viewerImages: ImageViewerItem[] = [];
  @Local viewerInitialIndex: number = 0;
  private loadSeq: number = 0;

  @Builder
  private buildImageViewerModal() {
    ImageViewer({
      images: this.viewerImages,
      initialIndex: this.viewerInitialIndex,
      onClose: () => {
        this.showImageViewer = false;
      }
    })
  }

  private openViewer(items: ImageViewerItem[], index: number): void {
    if (items.length === 0) {
      return;
    }
    this.viewerImages = items;
    this.viewerInitialIndex = index;
    this.showImageViewer = true;
  }

  private hasMainContent(): boolean {
    return this.detail.content.length > 0 || (this.detail.contentHtml ?? '').length > 0;
  }

  aboutToAppear(): void {
    if (this.topicId.length > 0) {
      this.loadTopic(this.topicId);
    }
  }

  @Monitor('topicId')
  onTopicIdChanged(): void {
    if (this.topicId.length > 0) {
      this.loadTopic(this.topicId);
    }
  }

  private async loadTopic(id: string): Promise<void> {
    this.loadSeq = this.loadSeq + 1;
    const seq: number = this.loadSeq;
    const cacheKey: string = `topic_detail_${this.topicType}_${id}`;
    const cached: TopicDetailData | null = await BangumiRepository.loadCachedJsonAsync<TopicDetailData>(cacheKey);
    const hasCache: boolean = cached !== null &&
      ((cached.content ?? '').length > 0 || (cached.contentHtml ?? '').length > 0 || (cached.replies ?? []).length > 0);
    const hasRichCache: boolean = cached !== null && cached.contentHtml !== undefined;
    if (hasCache && cached !== null) {
      this.detail = cached;
      if (this.detail.title.length === 0) {
        this.detail.title = this.titleHint;
      }
      this.isLoading = false;
      if (hasRichCache && ImmersiveHelper.shouldSkipBackgroundRefresh(
        true,
        this.session.settings.wifiOnlySilentRefresh,
        this.session.settings.cacheFreshMinutes,
        await ResponseCacheStore.getEntryAgeMinutesAsync(cacheKey)
      )) {
        return;
      }
    } else {
      const placeholder: TopicDetailData = new TopicDetailData();
      placeholder.topicType = this.topicType;
      placeholder.topicId = id;
      placeholder.title = this.titleHint;
      placeholder.groupName = this.sourceHint;
      placeholder.webUrl = this.webUrl;
      this.detail = placeholder;
      this.isLoading = true;
    }
    this.errorMessage = '';
    const res: RepoResponse<TopicDetailData | null> =
      await BangumiRepository.fetchTopicDetail(this.topicType, id, this.session.webCookie);
    if (seq !== this.loadSeq) {
      return;
    }
    if (res.ok && res.data !== null) {
      if (res.data.title.length === 0) {
        res.data.title = this.titleHint;
      }
      if (res.data.groupName.length === 0) {
        res.data.groupName = this.sourceHint;
      }
      this.detail = res.data;
      BangumiRepository.saveCachedJson<TopicDetailData>(cacheKey, res.data);
    } else if (!this.hasMainContent() && this.detail.replies.length === 0) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
  }

  @Builder
  private buildReplyRow(reply: TopicReplyItem) {
    Row({ space: DesignTokens.SPACE_MD_SM }) {
      if (reply.isSubReply) {
        Column().width(18)
      }
      BgmNetworkImage({
        imgUrl: reply.avatarUrl,
        imgWidth: reply.isSubReply ? 26 : 34,
        imgHeight: reply.isSubReply ? 26 : 34,
        imgRadius: reply.isSubReply ? 13 : 17,
        fallbackIcon: $r('sys.symbol.person_fill'),
        fallbackIconSize: reply.isSubReply ? 12 : 15
      })
      Column({ space: DesignTokens.SPACE_XS }) {
        Row({ space: DesignTokens.SPACE_SM_XS }) {
          Text(reply.authorName.length > 0 ? reply.authorName : '匿名用户')
            .fontSize(this.session.settings.scaledFont(reply.isSubReply ? 12 : 13))
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          Text(`${reply.floorText}${reply.timeText.length > 0 ? ` · ${TimeFormatHelper.formatDisplayTime(reply.timeText, this.session.settings.timeDisplayMode)}` : ''}`)
            .fontSize(11)
            .fontColor($r('app.color.text_tertiary'))
            .flexShrink(0)
        }
        .width('100%')

        BgmRichContentView({
          contentHtml: reply.contentHtml ?? '',
          fallbackText: reply.content,
          baseFontSize: this.session.settings.scaledReaderFont(reply.isSubReply ? 13 : 14),
          lineHeightRatio: 1.55,
          textColor: $r('app.color.text_secondary'),
          onOpenLink: (url: string) => {
            this.onOpenLink(url);
          },
          onOpenImages: (items: ImageViewerItem[], idx: number) => {
            this.openViewer(items, idx);
          }
        })

        if ((reply.reactions ?? []).length > 0) {
          BgmReactionsBar({ reactions: reply.reactions ?? [] })
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({
      left: DesignTokens.SPACE_XL,
      right: DesignTokens.SPACE_XL,
      top: DesignTokens.SPACE_MD_SM,
      bottom: DesignTokens.SPACE_MD_SM
    })
    .alignItems(VerticalAlign.Top)
  }

  build() {
    List({ space: 0 }) {
      ListItem() {
        Column({ space: DesignTokens.SPACE_MD }) {
          Text(this.detail.title.length > 0 ? this.detail.title : this.titleHint)
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .lineHeight(25)

          Row({ space: DesignTokens.SPACE_MD_SM }) {
            BgmNetworkImage({
              imgUrl: this.detail.authorAvatar,
              imgWidth: 34,
              imgHeight: 34,
              imgRadius: 17,
              fallbackIcon: $r('sys.symbol.person_fill'),
              fallbackIconSize: 16
            })
            Column({ space: DesignTokens.SPACE_XXS }) {
              Text(this.detail.authorName.length > 0 ? this.detail.authorName : '楼主')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text(this.detail.createdAt.length > 0
                ? `#1 · ${TimeFormatHelper.formatDisplayTime(this.detail.createdAt, this.session.settings.timeDisplayMode)}`
                : '#1 楼主')
                .fontSize(11)
                .fontColor($r('app.color.text_tertiary'))
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')

          Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

          if (this.isLoading && !this.hasMainContent()) {
            BgmSectionLoading({ message: '加载话题正文…', minHeight: 96 })
          } else if (this.errorMessage.length > 0 && !this.hasMainContent() && this.detail.replies.length === 0) {
            BgmErrorView({
              message: this.errorMessage,
              onRetry: () => {
                this.loadTopic(this.topicId);
              }
            })
          } else if (this.hasMainContent()) {
            BgmRichContentView({
              contentHtml: this.detail.contentHtml ?? '',
              fallbackText: this.detail.content,
              baseFontSize: this.session.settings.scaledReaderFont(14),
              lineHeightRatio: 1.6,
              textColor: $r('app.color.text_primary'),
              onOpenLink: (url: string) => {
                this.onOpenLink(url);
              },
              onOpenImages: (items: ImageViewerItem[], idx: number) => {
                this.openViewer(items, idx);
              }
            })
          } else {
            Text(`（该话题主楼无正文或需在 ${this.session.settings.siteDomain} 网页端登录后查看完整内容）`)
              .fontSize(13)
              .fontColor($r('app.color.text_tertiary'))
          }

          if ((this.detail.reactions ?? []).length > 0) {
            BgmReactionsBar({ reactions: this.detail.reactions ?? [] })
          }
        }
        .width('100%')
        .padding({
          left: DesignTokens.SPACE_XL,
          right: DesignTokens.SPACE_XL,
          top: DesignTokens.SPACE_MD,
          bottom: DesignTokens.SPACE_LG
        })
        .alignItems(HorizontalAlign.Start)
      }

      ListItem() {
        Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))
          .margin({ left: DesignTokens.SPACE_XL, right: DesignTokens.SPACE_XL })
      }

      ListItem() {
        Text(this.detail.replies.length > 0 ? `讨论回复 (${this.detail.replies.length} 楼)` : '讨论回复')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_secondary'))
          .padding({
            left: DesignTokens.SPACE_XL,
            right: DesignTokens.SPACE_XL,
            top: DesignTokens.SPACE_MD,
            bottom: DesignTokens.SPACE_XS
          })
      }

      if (this.isLoading && this.detail.replies.length === 0) {
        ListItem() {
          BgmSectionLoading({ message: '加载讨论楼层…', minHeight: 88 })
        }
      } else if (this.detail.replies.length === 0) {
        ListItem() {
          BgmEmptyView({ title: '暂无公开回复', subtitle: '该讨论帖目前还没有公开楼层回复' })
        }
      } else {
        ForEach(this.detail.replies, (reply: TopicReplyItem, idx: number) => {
          ListItem() {
            Column() {
              this.buildReplyRow(reply)
              if (idx < this.detail.replies.length - 1) {
                Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))
                  .margin({ left: DesignTokens.SPACE_XL, right: DesignTokens.SPACE_XL })
              }
            }
            .width('100%')
          }
        }, (reply: TopicReplyItem) => `stopic_rep_${reply.postId}`)
      }
    }
    .width('100%')
    .height('100%')
    .cachedCount(6, true)
    .contentEndOffset(DesignTokens.PAGE_MARGIN_BOTTOM + 12)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
    .bindContentCover($$this.showImageViewer, this.buildImageViewerModal(), {
      modalTransition: ModalTransition.ALPHA
    })
  }
}
