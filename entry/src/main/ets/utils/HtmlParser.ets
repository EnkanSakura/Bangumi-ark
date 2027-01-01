import {
  BlogDetailData,
  CatalogDetailData,
  CatalogItem,
  ChannelBlogItem,
  ChannelDiscussItem,
  ChannelFeaturedItem,
  ChannelFriendActivityItem,
  ChannelPageData,
  ChannelTagItem,
  GroupDetailData,
  GroupItem,
  GroupTopicSummary,
  PaginationInfo,
  RakuenTopicItem,
  ReactionItem,
  SubjectCommentItem,
  SubjectItem,
  SubjectTopicItem,
  TimelineActorHint,
  TimelineEventItem,
  TimelinePageData,
  TimelineTargetItem,
  TopicDetailData,
  TopicReplyItem,
  YearbookItem,
  YearbookSection
} from '../model/BangumiModels';
import { ApiConstants, ChannelMeta } from '../common/Constants';
import { RichContentParser } from './RichContentParser';

interface ClassifiedTimelineLink {
  kind: string;
  id: number;
  slug: string;
  topicType: string;
}

export class HtmlParser {
  static stripLargeImageUrl(url: string): string {
    if (url.length === 0) {
      return '';
    }
    const isLain: boolean = url.includes('lain.bgm.tv') || url.includes('lain.bangumi.tv') || url.startsWith('/pic/');
    if (!isLain) {
      return url;
    }
    return url
      .replace(/\/r\/\d+(?:x\d+)?\/pic\/cover\/(?:g|s|m|c|l)\//gi, '/pic/cover/c/')
      .replace(/\/r\/\d+(?:x\d+)?\/pic\/(?:crt|user|icon)\/(?:g|s|m|c|l)\//gi, (m: string) =>
        m.replace(/\/r\/\d+(?:x\d+)?\//i, '/').replace(/\/(?:g|s|m|c|l)\/$/i, '/m/')
      )
      .replace(/\/pic\/cover\/l\//gi, '/pic/cover/c/')
      .replace(/\/pic\/crt\/l\//gi, '/pic/crt/m/')
      .replace(/\/pic\/user\/l\//gi, '/pic/user/m/')
      .replace(/\/pic\/icon\/l\//gi, '/pic/icon/m/');
  }

  static toLargeImageUrl(url: string): string {
    if (url.length === 0) {
      return '';
    }
    const isLain: boolean = url.includes('lain.bgm.tv') || url.includes('lain.bangumi.tv') || url.startsWith('/pic/');
    if (!isLain) {
      return url;
    }
    return url
      .replace(/\/r\/\d+(?:x\d+)?\/pic\//gi, '/pic/')
      .replace(/\/pic\/cover\/(?:g|s|m|c|l)\//gi, '/pic/cover/l/')
      .replace(/\/pic\/crt\/(?:g|s|m|c|l)\//gi, '/pic/crt/l/')
      .replace(/\/pic\/user\/(?:g|s|m|c|l)\//gi, '/pic/user/l/')
      .replace(/\/pic\/icon\/(?:g|s|m|c|l)\//gi, '/pic/icon/l/');
  }

  static normalizeImageUrl(raw: string, webBase: string = ApiConstants.WEB_BASE, allowLarge: boolean = false): string {
    const trimmed: string = raw.trim();
    if (trimmed.length === 0) {
      return '';
    }
    let normalized: string = trimmed;
    if (trimmed.startsWith('https://')) {
      normalized = trimmed;
    } else if (trimmed.startsWith('http://')) {
      normalized = `https://${trimmed.substring(7)}`;
    } else if (trimmed.startsWith('//')) {
      normalized = `https:${trimmed}`;
    } else if (trimmed.startsWith('/')) {
      normalized = `${webBase}${trimmed}`;
    }
    return allowLarge ? normalized : HtmlParser.stripLargeImageUrl(normalized);
  }

  static decodeEntities(text: string): string {
    return text
      .replace(/&nbsp;/g, ' ')
      .replace(/&amp;/g, '&')
      .replace(/&lt;/g, '<')
      .replace(/&gt;/g, '>')
      .replace(/&quot;/g, '"')
      .replace(/&#039;/g, "'")
      .replace(/&#39;/g, "'")
      .replace(/&raquo;/g, '»')
      .replace(/&laquo;/g, '«')
      .replace(/&mdash;/g, '—')
      .replace(/&hellip;/g, '…');
  }

  static stripHtml(html: string): string {
    const withBreaks: string = html
      .replace(/<br\s*\/?>/gi, '\n')
      .replace(/<\/p>/gi, '\n')
      .replace(/<\/div>/gi, '\n')
      .replace(/<[^>]+>/g, '');
    return HtmlParser.decodeEntities(withBreaks)
      .replace(/\r\n/g, '\n')
      .replace(/\r/g, '\n')
      .replace(/[ \t]+\n/g, '\n')
      .replace(/\n{3,}/g, '\n\n')
      .trim();
  }

  static parseRakuenTopics(html: string, webBase: string = ApiConstants.WEB_BASE): RakuenTopicItem[] {
    const items: RakuenTopicItem[] = [];
    const liRegex: RegExp = /<li id="item_([a-z]+)_(\d+)"[^>]*>([\s\S]*?)<\/li>/g;
    let match: RegExpExecArray | null = liRegex.exec(html);
    while (match !== null && items.length < 80) {
      const topicType: string = match[1];
      const topicId: string = match[2];
      const block: string = match[3];

      const item: RakuenTopicItem = new RakuenTopicItem();
      item.topicType = topicType;
      item.id = topicId;
      item.webUrl = `${webBase}/rakuen/topic/${topicType}/${topicId}`;

      const avatarMatch: RegExpMatchArray | null = block.match(/background-image:url\('([^']+)'\)/);
      if (avatarMatch !== null && avatarMatch.length > 1) {
        item.avatarUrl = HtmlParser.normalizeImageUrl(avatarMatch[1], webBase);
      }

      const authorMatch: RegExpMatchArray | null = block.match(/<a[^>]+title="([^"]+)"[^>]+class="avatar/);
      if (authorMatch !== null && authorMatch.length > 1) {
        item.authorName = HtmlParser.decodeEntities(authorMatch[1]).trim();
      }

      const titleMatch: RegExpMatchArray | null = block.match(/class="title[^"]*"[^>]*>([\s\S]*?)<\/a>/);
      if (titleMatch !== null && titleMatch.length > 1) {
        item.title = HtmlParser.stripHtml(titleMatch[1]);
      }

      const replyMatch: RegExpMatchArray | null = block.match(/<small class="grey">\(\+?(\d+)\)<\/small>/);
      if (replyMatch !== null && replyMatch.length > 1) {
        const parsedReply: number = Number.parseInt(replyMatch[1], 10);
        item.replyCount = Number.isNaN(parsedReply) ? 0 : parsedReply;
      }

      const rowMatch: RegExpMatchArray | null = block.match(/<span class="row">([\s\S]*?)<\/span>/);
      if (rowMatch !== null && rowMatch.length > 1) {
        const rowHtml: string = rowMatch[1];
        const sourceMatch: RegExpMatchArray | null = rowHtml.match(/<a[^>]*>([\s\S]*?)<\/a>/);
        if (sourceMatch !== null && sourceMatch.length > 1) {
          item.sourceName = HtmlParser.stripHtml(sourceMatch[1]);
        }
        const timeMatch: RegExpMatchArray | null = rowHtml.match(/<small class="time">([\s\S]*?)<\/small>/);
        if (timeMatch !== null && timeMatch.length > 1) {
          item.timeText = HtmlParser.stripHtml(timeMatch[1]).replace(/^\.+/, '').trim();
        }
      }

      if (item.title.length > 0) {
        items.push(item);
      }
      match = liRegex.exec(html);
    }
    return items;
  }

  static parseCommentFloors(html: string, webBase: string = ApiConstants.WEB_BASE, maxReplies: number = 80): TopicReplyItem[] {
    const replies: TopicReplyItem[] = [];
    const commentIdx: number = html.indexOf('id="comment_list"');
    if (commentIdx < 0) {
      return replies;
    }
    const likesMap: Map<string, ReactionItem[]> = RichContentParser.parseDataLikesListScript(html, webBase);
    const commentSection: string = html.substring(commentIdx);
    const chunks: string[] = commentSection.split('<div id="post_');
    for (let i: number = 1; i < chunks.length && replies.length < maxReplies; i++) {
      const chunk: string = chunks[i];
      const idMatch: RegExpMatchArray | null = chunk.match(/^(\d+)"([^>]*)>/);
      if (idMatch === null) {
        continue;
      }
      const reply: TopicReplyItem = new TopicReplyItem();
      reply.postId = idMatch[1];
      const tagAttrs: string = idMatch.length > 2 ? idMatch[2] : '';
      reply.isSubReply = tagAttrs.includes('sub_reply_bg');

      const floorMatch: RegExpMatchArray | null = chunk.match(/class="floor-anchor">([^<]+)<\/a>\s*-\s*([^<]+)<\/small>/);
      if (floorMatch !== null && floorMatch.length > 2) {
        reply.floorText = floorMatch[1].trim();
        reply.timeText = floorMatch[2].trim();
      } else {
        reply.floorText = `#${i}`;
      }

      const avMatch: RegExpMatchArray | null = chunk.match(/background-image:url\('([^']+)'\)/);
      if (avMatch !== null && avMatch.length > 1) {
        reply.avatarUrl = HtmlParser.normalizeImageUrl(avMatch[1], webBase);
      }

      const nameMatch: RegExpMatchArray | null = chunk.match(/<strong>\s*<a[^>]*>([\s\S]*?)<\/a>\s*<\/strong>/);
      if (nameMatch !== null && nameMatch.length > 1) {
        reply.authorName = HtmlParser.stripHtml(nameMatch[1]);
      }

      // Main floor uses <div class="message"> while sub-reply uses <div class="cmt_sub_content">.
      // Extract with balanced <div> depth so nested quotes/code blocks never truncate content.
      let contentHtml: string = '';
      if (reply.isSubReply) {
        contentHtml = RichContentParser.extractBalancedTagInner(
          chunk,
          /<div[^>]*class="[^"]*\bcmt_sub_content\b[^"]*"[^>]*>/i,
          'div'
        );
      }
      if (contentHtml.length === 0) {
        contentHtml = RichContentParser.extractBalancedTagInner(
          chunk,
          /<div[^>]*class="[^"]*\bmessage\b[^"]*"[^>]*>/i,
          'div'
        );
      }
      reply.contentHtml = contentHtml;
      reply.content = RichContentParser.toPlainText(contentHtml);

      const gridReactions: ReactionItem[] = RichContentParser.parseReactionsGrid(chunk, webBase);
      const mergedReactions: ReactionItem[] = RichContentParser.mergeReactions(gridReactions, likesMap.get(reply.postId));
      if (mergedReactions.length > 0) {
        reply.reactions = mergedReactions;
      }

      if (reply.content.length > 0 || RichContentParser.hasVisualContent(contentHtml) || mergedReactions.length > 0) {
        replies.push(reply);
      }
    }
    return replies;
  }

  static parseTopicDetail(
    html: string,
    topicId: string,
    topicType: string,
    webBase: string = ApiConstants.WEB_BASE
  ): TopicDetailData {
    const detail: TopicDetailData = new TopicDetailData();
    detail.topicId = topicId;
    detail.topicType = topicType;
    detail.webUrl = `${webBase}/rakuen/topic/${topicType}/${topicId}`;

    const h1Match: RegExpMatchArray | null = html.match(/<h1[^>]*>([\s\S]*?)<\/h1>/);
    if (h1Match !== null && h1Match.length > 1) {
      const rawH1: string = h1Match[1];
      const brSplit: string[] = rawH1.split(/<br\s*\/?>/i);
      if (brSplit.length >= 2) {
        const groupLink: RegExpMatchArray | null = brSplit[0].match(/<a[^>]*>([\s\S]*?)<\/a>/);
        if (groupLink !== null && groupLink.length > 1) {
          detail.groupName = HtmlParser.stripHtml(groupLink[1]);
        }
        detail.title = HtmlParser.stripHtml(brSplit[brSplit.length - 1]);
      } else {
        detail.title = HtmlParser.stripHtml(rawH1);
      }
    }

    const likesMap: Map<string, ReactionItem[]> = RichContentParser.parseDataLikesListScript(html, webBase);
    const opMatch: RegExpMatchArray | null = html.match(/<div[^>]*class="postTopic[\s\S]*?(?=<div id="comment_list"|<div id="reply_wrapper")/);
    if (opMatch !== null && opMatch.length > 0) {
      const opHtml: string = opMatch[0];
      const opAvatar: RegExpMatchArray | null = opHtml.match(/background-image:url\('([^']+)'\)/);
      if (opAvatar !== null && opAvatar.length > 1) {
        detail.authorAvatar = HtmlParser.normalizeImageUrl(opAvatar[1], webBase);
      }
      const opAuthor: RegExpMatchArray | null = opHtml.match(/<strong>\s*<a[^>]*>([\s\S]*?)<\/a>\s*<\/strong>/);
      if (opAuthor !== null && opAuthor.length > 1) {
        detail.authorName = HtmlParser.stripHtml(opAuthor[1]);
      }
      const opTime: RegExpMatchArray | null = opHtml.match(/#1\s*-\s*([^<]+)<\/small>/);
      if (opTime !== null && opTime.length > 1) {
        detail.createdAt = HtmlParser.stripHtml(opTime[1]);
      }
      const opBodyHtml: string = RichContentParser.extractBalancedTagInner(
        opHtml,
        /<div[^>]*class="[^"]*\btopic_content\b[^"]*"[^>]*>/i,
        'div'
      );
      detail.contentHtml = opBodyHtml;
      detail.content = RichContentParser.toPlainText(opBodyHtml);

      const opIdMatch: RegExpMatchArray | null = opHtml.match(/id="post_(\d+)"/) ??
        opHtml.match(/data-like-related-id="(\d+)"/);
      const opPostId: string = opIdMatch !== null && opIdMatch.length > 1 ? opIdMatch[1] : topicId;
      const opGridReactions: ReactionItem[] = RichContentParser.parseReactionsGrid(opHtml, webBase);
      const opMerged: ReactionItem[] = RichContentParser.mergeReactions(
        opGridReactions,
        likesMap.get(opPostId) ?? likesMap.get(topicId)
      );
      if (opMerged.length > 0) {
        detail.reactions = opMerged;
      }
    }

    detail.replies = HtmlParser.parseCommentFloors(html, webBase, 80);
    return detail;
  }

  static parseEpisodeReplies(html: string, webBase: string = ApiConstants.WEB_BASE): TopicReplyItem[] {
    return HtmlParser.parseCommentFloors(html, webBase, 100);
  }

  static parsePaginationInfo(html: string): PaginationInfo {
    const info: PaginationInfo = new PaginationInfo();
    if (html.length === 0) {
      return info;
    }

    let pagerHtml: string = '';
    const pageInnerMatch: RegExpMatchArray | null = html.match(/<div[^>]*class="[^"]*page_inner[^"]*"[^>]*>([\s\S]*?)<\/div>/);
    if (pageInnerMatch !== null && pageInnerMatch.length > 1) {
      pagerHtml = pageInnerMatch[1];
    } else {
      const tmlPagerMatch: RegExpMatchArray | null = html.match(/<div[^>]*id="tmlPager"[^>]*>([\s\S]*?)<\/div>/);
      if (tmlPagerMatch !== null && tmlPagerMatch.length > 1) {
        pagerHtml = tmlPagerMatch[1];
      }
    }
    if (pagerHtml.trim().length === 0) {
      return info;
    }

    let currentPage: number = 1;
    let totalPages: number = 1;
    let hasExplicitTotal: boolean = false;

    const edgeMatch: RegExpMatchArray | null = pagerHtml.match(/class="p_edge"[^>]*>\s*\((?:&nbsp;|\s)*(\d+)(?:&nbsp;|\s)*\/(?:&nbsp;|\s)*(\d+)(?:&nbsp;|\s)*\)/);
    if (edgeMatch !== null && edgeMatch.length > 2) {
      const curParsed: number = Number.parseInt(edgeMatch[1], 10);
      const totParsed: number = Number.parseInt(edgeMatch[2], 10);
      if (!Number.isNaN(curParsed) && curParsed >= 1) {
        currentPage = curParsed;
      }
      if (!Number.isNaN(totParsed) && totParsed >= 1) {
        totalPages = totParsed;
        hasExplicitTotal = true;
      }
    }

    const curMatch: RegExpMatchArray | null = pagerHtml.match(/class="p_cur"[^>]*>\s*(\d+)\s*</);
    if (curMatch !== null && curMatch.length > 1) {
      const curParsed: number = Number.parseInt(curMatch[1], 10);
      if (!Number.isNaN(curParsed) && curParsed >= 1) {
        currentPage = curParsed;
      }
    }

    let maxLinkedPage: number = currentPage;
    let hasNextIndicator: boolean = false;
    const linkRegex: RegExp = /<a[^>]+href="([^"]*)"[^>]*>([\s\S]*?)<\/a>/g;
    let linkMatch: RegExpExecArray | null = linkRegex.exec(pagerHtml);
    while (linkMatch !== null) {
      const href: string = linkMatch[1];
      const text: string = HtmlParser.decodeEntities(linkMatch[2].replace(/<[^>]+>/g, '')).trim();
      const pageQueryMatch: RegExpMatchArray | null = href.match(/[?&]page=(\d+)/);
      const pageHtmlMatch: RegExpMatchArray | null = href.match(/\/(\d+)\.html(?:\?|$)/);
      if (pageQueryMatch !== null && pageQueryMatch.length > 1) {
        const pNum: number = Number.parseInt(pageQueryMatch[1], 10);
        if (!Number.isNaN(pNum) && pNum > maxLinkedPage) {
          maxLinkedPage = pNum;
        }
      } else if (pageHtmlMatch !== null && pageHtmlMatch.length > 1) {
        const pNum: number = Number.parseInt(pageHtmlMatch[1], 10);
        if (!Number.isNaN(pNum) && pNum > maxLinkedPage) {
          maxLinkedPage = pNum;
        }
      }
      if (/^\d+$/.test(text)) {
        const tNum: number = Number.parseInt(text, 10);
        if (!Number.isNaN(tNum) && tNum > maxLinkedPage) {
          maxLinkedPage = tNum;
        }
      }
      if (
        text === '››' ||
        text === '»' ||
        text === '›|' ||
        text.includes('下一页') ||
        text.includes('下页') ||
        text.includes('更早') ||
        text.includes('加载更多') ||
        linkMatch[2].includes('&rsaquo;') ||
        linkMatch[2].includes('&raquo;')
      ) {
        hasNextIndicator = true;
      }
      linkMatch = linkRegex.exec(pagerHtml);
    }

    if (!hasExplicitTotal) {
      totalPages = maxLinkedPage >= currentPage ? maxLinkedPage : currentPage;
    } else if (totalPages < currentPage) {
      totalPages = currentPage;
    }

    info.currentPage = currentPage;
    info.totalPages = totalPages;
    if (hasExplicitTotal) {
      info.hasMore = currentPage < totalPages;
    } else {
      info.hasMore = maxLinkedPage > currentPage || hasNextIndicator;
      if (info.hasMore && info.totalPages <= currentPage) {
        info.totalPages = currentPage + 1;
      }
    }
    return info;
  }

  static isGuestTimelineHtml(html: string): boolean {
    if (html.length === 0) {
      return false;
    }
    return html.includes('class="guest login"') || html.includes('所有人的时间胶囊');
  }

  static isUserNotFoundHtml(html: string): boolean {
    if (html.length === 0) {
      return false;
    }
    if (html.includes('id="colunmNotice"') || html.includes('数据库中没有查询到该用户的信息')) {
      return true;
    }
    // Full HTML document without #timeline indicates missing/invalid user profile page.
    // Empty ajax=1 pagination fragments omit <html and must return false.
    return html.includes('<html') && !html.includes('id="timeline"');
  }

  private static findFirstBoundary(text: string, markers: string[]): number {
    let best: number = text.length;
    for (let i: number = 0; i < markers.length; i++) {
      const idx: number = text.indexOf(markers[i]);
      if (idx >= 0 && idx < best) {
        best = idx;
      }
    }
    return best;
  }

  private static targetKey(kind: string, id: number, slug: string): string {
    return id > 0 ? `${kind}:${id}` : `${kind}:${slug}`;
  }

  private static classifyLinkHref(href: string): ClassifiedTimelineLink | null {
    const blogMatch: RegExpMatchArray | null = href.match(/\/blog\/(\d+)(?:[/?#]|$)/);
    if (blogMatch !== null && blogMatch.length > 1) {
      const id: number = Number.parseInt(blogMatch[1], 10);
      if (!Number.isNaN(id) && id > 0) {
        return { kind: 'blog', id: id, slug: '', topicType: '' };
      }
    }
    const topicMatch: RegExpMatchArray | null = href.match(/\/(group|subject)\/topic\/(\d+)(?:[/?#]|$)/);
    if (topicMatch !== null && topicMatch.length > 2) {
      const id: number = Number.parseInt(topicMatch[2], 10);
      if (!Number.isNaN(id) && id > 0) {
        return { kind: 'topic', id: id, slug: '', topicType: topicMatch[1] };
      }
    }
    const catalogMatch: RegExpMatchArray | null = href.match(/\/index\/(\d+)(?:[/?#]|$)/);
    if (catalogMatch !== null && catalogMatch.length > 1) {
      const id: number = Number.parseInt(catalogMatch[1], 10);
      if (!Number.isNaN(id) && id > 0) {
        return { kind: 'catalog', id: id, slug: '', topicType: '' };
      }
    }
    const groupMatch: RegExpMatchArray | null = href.match(/\/group\/([^/"'?#]+)(?:[/?#]|$)/);
    if (groupMatch !== null && groupMatch.length > 1) {
      const slug: string = HtmlParser.decodeEntities(groupMatch[1]).trim();
      if (slug.length > 0 && slug !== 'topic') {
        return { kind: 'group', id: 0, slug: slug, topicType: '' };
      }
    }
    const charMatch: RegExpMatchArray | null = href.match(/\/character\/(\d+)(?:[/?#]|$)/);
    if (charMatch !== null && charMatch.length > 1) {
      const id: number = Number.parseInt(charMatch[1], 10);
      if (!Number.isNaN(id) && id > 0) {
        return { kind: 'character', id: id, slug: '', topicType: '' };
      }
    }
    const personMatch: RegExpMatchArray | null = href.match(/\/person\/(\d+)(?:[/?#]|$)/);
    if (personMatch !== null && personMatch.length > 1) {
      const id: number = Number.parseInt(personMatch[1], 10);
      if (!Number.isNaN(id) && id > 0) {
        return { kind: 'person', id: id, slug: '', topicType: '' };
      }
    }
    const subjectMatch: RegExpMatchArray | null = href.match(/\/subject\/(\d+)(?:[/?#]|$)/);
    if (subjectMatch !== null && subjectMatch.length > 1) {
      const id: number = Number.parseInt(subjectMatch[1], 10);
      if (!Number.isNaN(id) && id > 0) {
        return { kind: 'subject', id: id, slug: '', topicType: '' };
      }
    }
    const userMatch: RegExpMatchArray | null = href.match(/\/user\/([^/"'?#]+)(?:[/?#]|$)/);
    if (userMatch !== null && userMatch.length > 1) {
      const slug: string = HtmlParser.decodeEntities(userMatch[1]).trim();
      if (slug.length > 0) {
        return { kind: 'relation', id: 0, slug: slug, topicType: '' };
      }
    }
    return null;
  }

  private static buildTargetWebUrl(
    kind: string,
    id: number,
    slug: string,
    topicType: string,
    webBase: string
  ): string {
    if (kind === 'blog' && id > 0) {
      return `${webBase}/blog/${id}`;
    }
    if (kind === 'topic' && id > 0) {
      return `${webBase}/rakuen/topic/${topicType.length > 0 ? topicType : 'group'}/${id}`;
    }
    if (kind === 'catalog' && id > 0) {
      return `${webBase}/index/${id}`;
    }
    if (kind === 'group' && slug.length > 0) {
      return `${webBase}/group/${slug}`;
    }
    if (kind === 'character' && id > 0) {
      return `${webBase}/character/${id}`;
    }
    if (kind === 'person' && id > 0) {
      return `${webBase}/person/${id}`;
    }
    if (kind === 'subject' && id > 0) {
      return `${webBase}/subject/${id}`;
    }
    if (kind === 'relation' && slug.length > 0) {
      return `${webBase}/user/${slug}`;
    }
    return '';
  }

  static parseTimelineEvents(
    html: string,
    webBase: string = ApiConstants.WEB_BASE,
    isUserProfile: boolean = false,
    actor?: TimelineActorHint
  ): TimelineEventItem[] {
    const events: TimelineEventItem[] = [];
    const liRegex: RegExp = /<li id="tml_(\d+)"([^>]*)>([\s\S]*?)<\/li>/g;
    const headerMarkers: string[] = [
      '<div class="card',
      '<div class="collectInfo',
      '<div class="quote',
      '<div class="comment',
      '<div class="info_sub',
      '<div class="imgs',
      '<div class="likes_grid',
      '<div class="post_actions',
      '<p class="status',
      '<p class="date"'
    ];
    const actorHintId: string = (actor?.id ?? '').trim();
    const actorHintName: string = (actor?.name ?? '').trim();
    const actorHintAvatar: string = (actor?.avatar ?? '').trim();

    let match: RegExpExecArray | null = liRegex.exec(html);
    while (match !== null && events.length < 40) {
      const tmlId: string = match[1];
      const liAttrs: string = match[2];
      const block: string = match[3];
      const item: TimelineEventItem = new TimelineEventItem();
      item.id = tmlId;

      let actorUserId: string = '';
      const dataUserMatch: RegExpMatchArray | null = liAttrs.match(/data-item-user="([^"]+)"/);
      if (dataUserMatch !== null && dataUserMatch.length > 1) {
        actorUserId = HtmlParser.decodeEntities(dataUserMatch[1]).trim();
      }
      if (isUserProfile && actorUserId.length === 0 && actorHintId.length > 0) {
        actorUserId = actorHintId;
      }

      const avMatch: RegExpMatchArray | null = block.match(/background-image:\s*url\((?:&quot;|['"])?([^'")]+?)(?:&quot;|['"])?\)/);
      if (avMatch !== null && avMatch.length > 1) {
        item.userAvatar = HtmlParser.normalizeImageUrl(avMatch[1], webBase);
      } else if (isUserProfile && actorHintAvatar.length > 0) {
        item.userAvatar = HtmlParser.normalizeImageUrl(actorHintAvatar, webBase);
      }

      // Extract headline area up to structural section boundary so nested <span> never truncates it
      // and <div class="post_actions date"> (/group/topic/366561 "API") is excluded.
      let headerHtml: string = '';
      const infoOpenMatch: RegExpMatchArray | null = block.match(/<span class="info[^"]*">/);
      if (infoOpenMatch !== null && infoOpenMatch.index !== undefined) {
        const infoStart: number = infoOpenMatch.index + infoOpenMatch[0].length;
        const infoArea: string = block.substring(infoStart);
        const endIdx: number = HtmlParser.findFirstBoundary(infoArea, headerMarkers);
        headerHtml = infoArea.substring(0, endIdx);
        if (endIdx === infoArea.length) {
          headerHtml = headerHtml.replace(/<\/span>\s*$/, '');
        }
      }

      // Determine actor userName; on user profile pages (/user/{id}/timeline), info_full omits actor link.
      let actorLinkMatched: boolean = false;
      if (isUserProfile) {
        item.userName = actorHintName.length > 0 ? actorHintName : actorHintId;
      } else if (headerHtml.length > 0) {
        const userLinkRegex: RegExp = /<a[^>]+href="[^"]*\/user\/([^/"'?#]+)"[^>]*>([\s\S]*?)<\/a>/g;
        let um: RegExpExecArray | null = userLinkRegex.exec(headerHtml);
        while (um !== null) {
          const uid: string = HtmlParser.decodeEntities(um[1]).trim();
          const uname: string = HtmlParser.stripHtml(um[2]);
          if (actorUserId.length > 0 && uid === actorUserId) {
            if (uname.length > 0 && item.userName.length === 0) {
              item.userName = uname;
              actorLinkMatched = true;
              break;
            }
          } else if (actorUserId.length === 0 && uname.length > 0 && item.userName.length === 0) {
            item.userName = uname;
            actorUserId = uid;
            actorLinkMatched = true;
            break;
          }
          um = userLinkRegex.exec(headerHtml);
        }
        if (!actorLinkMatched && item.userName.length === 0 && actorUserId.length > 0) {
          item.userName = actorUserId;
        }
      }

      const cleanedAction: string = HtmlParser.stripHtml(headerHtml);
      if (!isUserProfile && item.userName.length > 0 && cleanedAction.startsWith(item.userName)) {
        item.actionText = cleanedAction.substring(item.userName.length).trim();
      } else {
        item.actionText = cleanedAction;
      }

      // Quote / status / info_sub content
      const statusMatch: RegExpMatchArray | null = block.match(/<p class="status">([\s\S]*?)<\/p>/);
      const hasStatus: boolean = statusMatch !== null && statusMatch.length > 1;
      const quoteMatch: RegExpMatchArray | null = block.match(/<div class="(?:quote|comment)">([\s\S]*?)<\/div>/);
      const infoSubMatch: RegExpMatchArray | null = block.match(/<div class="info_sub">([\s\S]*?)<\/div>/);
      if (quoteMatch !== null && quoteMatch.length > 1) {
        item.commentQuote = HtmlParser.stripHtml(quoteMatch[1]);
      } else if (hasStatus && statusMatch !== null) {
        const statusText: string = HtmlParser.stripHtml(statusMatch[1]);
        if (statusText.startsWith('更新了签名:') || statusText.startsWith('更新了签名：')) {
          if (item.actionText.length === 0) {
            item.actionText = '更新了签名';
          }
          item.commentQuote = statusText.substring(6).trim();
        } else {
          if (item.actionText.length === 0) {
            item.actionText = '吐槽';
          }
          item.commentQuote = statusText;
        }
      } else if (infoSubMatch !== null && infoSubMatch.length > 1) {
        item.commentQuote = HtmlParser.stripHtml(infoSubMatch[1]);
      }

      // Card titles & thumbnails (card section + div.imgs + inline header <img>)
      const cardIdx: number = block.indexOf('<div class="card');
      const cardEndIdx: number = cardIdx >= 0 ? block.indexOf('<div class="post_actions', cardIdx) : -1;
      const cardSection: string = cardIdx >= 0
        ? (cardEndIdx > cardIdx ? block.substring(cardIdx, cardEndIdx) : block.substring(cardIdx))
        : '';

      const imgsIdx: number = block.indexOf('<div class="imgs"');
      let imgsSection: string = '';
      if (imgsIdx >= 0) {
        const imgsClose: number = block.indexOf('</div>', imgsIdx);
        imgsSection = imgsClose > imgsIdx ? block.substring(imgsIdx, imgsClose) : block.substring(imgsIdx);
      }

      const imageMap: Map<string, string> = new Map<string, string>();
      const relationImgList: string[] = [];
      const imgSources: string[] = [headerHtml, imgsSection, cardSection];
      for (let sIdx: number = 0; sIdx < imgSources.length; sIdx++) {
        const srcHtml: string = imgSources[sIdx];
        if (srcHtml.length === 0) {
          continue;
        }
        const imgAnchorRegex: RegExp = /<a[^>]+href="([^"]+)"[^>]*>([\s\S]*?)<\/a>/g;
        let iam: RegExpExecArray | null = imgAnchorRegex.exec(srcHtml);
        while (iam !== null) {
          const href: string = iam[1];
          const inner: string = iam[2];
          const imgMatch: RegExpMatchArray | null = inner.match(/<img[^>]+src="([^"]*pic\/(?:cover|crt|person|icon|user)[^"]*)"/);
          if (imgMatch !== null && imgMatch.length > 1) {
            const cls: ClassifiedTimelineLink | null = HtmlParser.classifyLinkHref(href);
            if (cls !== null) {
              const normImg: string = HtmlParser.normalizeImageUrl(imgMatch[1], webBase);
              const key: string = HtmlParser.targetKey(cls.kind, cls.id, cls.slug);
              if (!imageMap.has(key)) {
                imageMap.set(key, normImg);
              }
              if (cls.kind === 'relation' && sIdx === 1) {
                relationImgList.push(normImg);
              }
            }
          }
          iam = imgAnchorRegex.exec(srcHtml);
        }
      }

      const cardTitleMap: Map<number, string> = new Map<number, string>();
      if (cardSection.length > 0) {
        const cardTitleRegex: RegExp = /<p class="title">\s*<a[^>]+href="[^"]*\/subject\/(\d+)[^"]*"[^>]*>([\s\S]*?)(?:<small|<\/a>)/g;
        let ctm: RegExpExecArray | null = cardTitleRegex.exec(cardSection);
        while (ctm !== null) {
          const sid: number = Number.parseInt(ctm[1], 10);
          const titleText: string = HtmlParser.stripHtml(ctm[2]);
          if (!Number.isNaN(sid) && sid > 0 && titleText.length > 0 && !cardTitleMap.has(sid)) {
            cardTitleMap.set(sid, titleText);
          }
          ctm = cardTitleRegex.exec(cardSection);
        }
      }

      // Extract ALL structured target links strictly inside headerHtml
      const targets: TimelineTargetItem[] = [];
      const seenTargets: Set<string> = new Set<string>();
      if (headerHtml.length > 0) {
        const linkRegex: RegExp = /<a[^>]+href="([^"]+)"([^>]*)>([\s\S]*?)<\/a>/g;
        let lm: RegExpExecArray | null = linkRegex.exec(headerHtml);
        while (lm !== null) {
          const href: string = lm[1];
          const attrs: string = lm[2];
          const linkText: string = HtmlParser.stripHtml(lm[3]);
          if (linkText.length === 0) {
            lm = linkRegex.exec(headerHtml);
            continue;
          }
          const cls: ClassifiedTimelineLink | null = HtmlParser.classifyLinkHref(href);
          if (cls === null) {
            lm = linkRegex.exec(headerHtml);
            continue;
          }
          if (cls.kind === 'relation') {
            // On global/friends timeline, skip actor link; on user profile timeline, every /user/ link is a friend target.
            if (!isUserProfile && ((actorUserId.length > 0 && cls.slug === actorUserId) ||
              (item.userName.length > 0 && linkText === item.userName))) {
              lm = linkRegex.exec(headerHtml);
              continue;
            }
          }
          const key: string = HtmlParser.targetKey(cls.kind, cls.id, cls.slug);
          if (seenTargets.has(key)) {
            lm = linkRegex.exec(headerHtml);
            continue;
          }
          seenTargets.add(key);

          let title: string = linkText;
          let subtitle: string = '';
          if (cls.kind === 'subject') {
            const cnAttrMatch: RegExpMatchArray | null = attrs.match(/data-subject-name-cn="([^"]+)"/);
            if (cnAttrMatch !== null && cnAttrMatch.length > 1) {
              title = HtmlParser.decodeEntities(cnAttrMatch[1]).trim();
            } else {
              const cardTitle: string | undefined = cardTitleMap.get(cls.id);
              if (cardTitle !== undefined && cardTitle.length > 0) {
                title = cardTitle;
              }
            }
          } else if (cls.kind === 'relation') {
            subtitle = `@${cls.slug}`;
          }

          const target: TimelineTargetItem = {
            kind: cls.kind,
            id: cls.id,
            slug: cls.slug,
            title: title,
            subtitle: subtitle,
            image: imageMap.get(key) ?? '',
            topicType: cls.topicType,
            webUrl: HtmlParser.buildTargetWebUrl(cls.kind, cls.id, cls.slug, cls.topicType, webBase)
          };
          targets.push(target);
          lm = linkRegex.exec(headerHtml);
        }
      }

      // Fallback for progress ep events where headerHtml only links /subject/ep/{epId} while card links /subject/{sid}
      let hasSubjectTarget: boolean = false;
      for (let tIdx: number = 0; tIdx < targets.length; tIdx++) {
        if (targets[tIdx].kind === 'subject') {
          hasSubjectTarget = true;
          break;
        }
      }
      if (!hasSubjectTarget && cardSection.length > 0) {
        const subjCardMatch: RegExpMatchArray | null = cardSection.match(/\/subject\/(\d+)/);
        if (subjCardMatch !== null && subjCardMatch.length > 1) {
          const sid: number = Number.parseInt(subjCardMatch[1], 10);
          if (!Number.isNaN(sid) && sid > 0) {
            const cnMatch: RegExpMatchArray | null = block.match(/data-subject-name-cn="([^"]+)"/);
            const cardTitle: string | undefined = cardTitleMap.get(sid);
            const fallbackTitle: string = (cnMatch !== null && cnMatch.length > 1)
              ? HtmlParser.decodeEntities(cnMatch[1]).trim()
              : (cardTitle !== undefined ? cardTitle : '');
            const key: string = HtmlParser.targetKey('subject', sid, '');
            const cardCoverMatch: RegExpMatchArray | null = cardSection.match(/<img[^>]+src="([^"]*pic\/cover[^"]*)"/);
            const imgUrl: string = imageMap.get(key) ??
              (cardCoverMatch !== null && cardCoverMatch.length > 1
                ? HtmlParser.normalizeImageUrl(cardCoverMatch[1], webBase)
                : '');
            const subjTarget: TimelineTargetItem = {
              kind: 'subject',
              id: sid,
              slug: '',
              title: fallbackTitle,
              subtitle: '',
              image: imgUrl,
              topicType: '',
              webUrl: `${webBase}/subject/${sid}`
            };
            targets.push(subjTarget);
          }
        }
      }

      // Positional fallback for multi-target relation items where header uses username and div.imgs uses numeric UID.
      if (relationImgList.length > 0) {
        const relTargets: TimelineTargetItem[] = [];
        for (let tIdx: number = 0; tIdx < targets.length; tIdx++) {
          if (targets[tIdx].kind === 'relation') {
            relTargets.push(targets[tIdx]);
          }
        }
        if (relTargets.length === relationImgList.length) {
          for (let rIdx: number = 0; rIdx < relTargets.length; rIdx++) {
            if (relTargets[rIdx].image.length === 0) {
              relTargets[rIdx].image = relationImgList[rIdx];
            }
          }
        }
      }

      // Cover & fallback thumbnail
      let fallbackCover: string = '';
      const coverMatch: RegExpMatchArray | null = block.match(/<img[^>]+src="([^"]*pic\/cover[^"]*)"/);
      if (coverMatch !== null && coverMatch.length > 1) {
        fallbackCover = HtmlParser.normalizeImageUrl(coverMatch[1], webBase);
        item.subjectCover = fallbackCover;
      }
      let fallbackEventImage: string = fallbackCover;
      if (fallbackEventImage.length === 0) {
        const mediaMatch: RegExpMatchArray | null = block.match(/<img[^>]+src="([^"]*pic\/(?:crt|person|icon|user)[^"]*)"/);
        if (mediaMatch !== null && mediaMatch.length > 1) {
          fallbackEventImage = HtmlParser.normalizeImageUrl(mediaMatch[1], webBase);
        }
      }

      // Assign targets array & backfill legacy single-target fields for full backward compatibility
      if (targets.length > 0) {
        item.targets = targets;
      }

      for (let tIdx: number = 0; tIdx < targets.length; tIdx++) {
        const t: TimelineTargetItem = targets[tIdx];
        if (t.kind === 'blog' && (item.blogId ?? 0) === 0) {
          item.blogId = t.id;
          item.blogTitle = t.title;
        } else if (t.kind === 'catalog' && (item.catalogId ?? 0) === 0) {
          item.catalogId = t.id;
          item.catalogTitle = t.title;
        } else if (t.kind === 'topic' && (item.topicId ?? 0) === 0) {
          item.topicId = t.id;
          item.topicType = t.topicType;
          item.topicTitle = t.title;
        } else if (t.kind === 'group' && (item.groupSlug ?? '').length === 0) {
          item.groupSlug = t.slug;
          item.groupName = t.title;
        } else if (t.kind === 'character' && (item.characterId ?? 0) === 0) {
          item.characterId = t.id;
        } else if (t.kind === 'person' && (item.personId ?? 0) === 0) {
          item.personId = t.id;
        } else if (t.kind === 'relation' && (item.targetUserId ?? '').length === 0) {
          item.targetUserId = t.slug;
          item.targetUserName = t.title;
        } else if (t.kind === 'subject' && item.subjectId === 0) {
          item.subjectId = t.id;
          item.subjectTitle = t.title;
          if (item.subjectCover.length === 0 && t.image.length > 0) {
            item.subjectCover = t.image;
          }
        }
      }

      if (targets.length > 0) {
        const primary: TimelineTargetItem = targets[0];
        if (primary.image.length > 0) {
          item.eventImage = primary.image;
        } else if (fallbackEventImage.length > 0) {
          item.eventImage = fallbackEventImage;
        }
        item.webUrl = primary.webUrl;
        if (primary.kind === 'subject') {
          item.eventKind = (item.actionText.includes('添加了新') || item.actionText.includes('编辑了'))
            ? 'wiki'
            : 'subject';
        } else {
          item.eventKind = primary.kind;
        }
      } else if (hasStatus) {
        item.eventKind = 'say';
        const statusLinkMatch: RegExpMatchArray | null = block.match(/href="([^"]*\/user\/[^/"]+\/timeline\/status\/\d+)"/);
        if (statusLinkMatch !== null && statusLinkMatch.length > 1) {
          item.webUrl = HtmlParser.normalizeImageUrl(statusLinkMatch[1], webBase);
        } else {
          item.webUrl = '';
        }
      } else {
        item.eventKind = '';
        item.webUrl = '';
      }

      const tipMatch: RegExpMatchArray | null = block.match(/class="titleTip"[^>]*>([^<]+)<\/(?:span|a)>/);
      if (tipMatch !== null && tipMatch.length > 1) {
        item.timeText = HtmlParser.decodeEntities(tipMatch[1]).trim();
      } else {
        const dateMatch: RegExpMatchArray | null = block.match(/<(?:p|div) class="(?:post_actions )?date">([\s\S]*?)<\/(?:p|div)>/);
        if (dateMatch !== null && dateMatch.length > 1) {
          item.timeText = HtmlParser.stripHtml(dateMatch[1]).replace(/·.*$/, '').trim();
        }
      }

      if (item.userName.length > 0 || item.actionText.length > 0 || item.commentQuote.length > 0) {
        events.push(item);
      }
      match = liRegex.exec(html);
    }
    return events;
  }

  static parseTimelinePage(
    html: string,
    webBase: string = ApiConstants.WEB_BASE,
    isUserProfile: boolean = false,
    actor?: TimelineActorHint
  ): TimelinePageData {
    const page: TimelinePageData = new TimelinePageData();
    page.items = HtmlParser.parseTimelineEvents(html, webBase, isUserProfile, actor);
    const pager: PaginationInfo = HtmlParser.parsePaginationInfo(html);
    page.currentPage = pager.currentPage;
    page.totalPages = pager.totalPages;
    page.hasMore = page.items.length > 0 && pager.hasMore;
    return page;
  }

  static parseSubjectComments(html: string, webBase: string = ApiConstants.WEB_BASE): SubjectCommentItem[] {
    const comments: SubjectCommentItem[] = [];
    const boxIdx: number = html.indexOf('id="comment_box"');
    if (boxIdx < 0) {
      return comments;
    }
    const section: string = html.substring(boxIdx);
    const chunks: string[] = section.split('<div class="item clearit"');
    for (let i: number = 1; i < chunks.length && comments.length < 30; i++) {
      const chunk: string = chunks[i];
      const item: SubjectCommentItem = new SubjectCommentItem();
      item.id = `cmt_${i}`;

      const uidMatch: RegExpMatchArray | null = chunk.match(/data-item-user="([^"]+)"/);
      if (uidMatch !== null && uidMatch.length > 1) {
        item.id = `${uidMatch[1]}_${i}`;
      }

      const avMatch: RegExpMatchArray | null = chunk.match(/background-image:url\('([^']+)'\)/);
      if (avMatch !== null && avMatch.length > 1) {
        item.userAvatar = HtmlParser.normalizeImageUrl(avMatch[1], webBase);
      }

      const nameMatch: RegExpMatchArray | null = chunk.match(/<a[^>]+href="\/user\/[^"]+"[^>]+class="l"[^>]*>([\s\S]*?)<\/a>/);
      if (nameMatch !== null && nameMatch.length > 1) {
        item.userName = HtmlParser.stripHtml(nameMatch[1]);
      }

      const starMatch: RegExpMatchArray | null = chunk.match(/class="starlight stars(\d+)"/);
      if (starMatch !== null && starMatch.length > 1) {
        const parsedStar: number = Number.parseInt(starMatch[1], 10);
        item.rating = Number.isNaN(parsedStar) ? 0 : parsedStar;
      }

      const timeMatch: RegExpMatchArray | null = chunk.match(/<small class="grey">@\s*([^<]+)<\/small>/);
      if (timeMatch !== null && timeMatch.length > 1) {
        item.timeText = HtmlParser.decodeEntities(timeMatch[1]).trim();
      }

      const statusMatch: RegExpMatchArray | null = chunk.match(/<small class="grey">\s*([^@<]+?)\s*<\/small>/);
      if (statusMatch !== null && statusMatch.length > 1) {
        item.statusText = HtmlParser.decodeEntities(statusMatch[1]).trim();
      }

      const bodyMatch: RegExpMatchArray | null = chunk.match(/<p class="comment">([\s\S]*?)<\/p>/);
      if (bodyMatch !== null && bodyMatch.length > 1) {
        item.content = HtmlParser.stripHtml(bodyMatch[1]);
      }

      if (item.content.length > 0) {
        comments.push(item);
      }
    }
    return comments;
  }

  static parseBlogList(html: string, webBase: string = ApiConstants.WEB_BASE, maxItems: number = 24): ChannelBlogItem[] {
    const blogs: ChannelBlogItem[] = [];
    const listIdx: number = html.indexOf('id="entry_list"');
    if (listIdx < 0) {
      return blogs;
    }
    const sectionEnd: number = html.indexOf('<table class="topic_list"', listIdx);
    const section: string = sectionEnd > listIdx
      ? html.substring(listIdx, sectionEnd)
      : html.substring(listIdx);
    const chunks: string[] = section.split('<div class="item');
    for (let i: number = 1; i < chunks.length && blogs.length < maxItems; i++) {
      const chunk: string = chunks[i];
      const titleMatch: RegExpMatchArray | null = chunk.match(/<h2 class="title">\s*<a[^>]+href="\/blog\/(\d+)"[^>]*>([\s\S]*?)<\/a>/);
      if (titleMatch === null || titleMatch.length < 3) {
        continue;
      }
      const b: ChannelBlogItem = new ChannelBlogItem();
      b.id = titleMatch[1];
      b.title = HtmlParser.stripHtml(titleMatch[2]);
      b.webUrl = `${webBase}/blog/${b.id}`;

      const coverMatch: RegExpMatchArray | null = chunk.match(/<p class="cover">[\s\S]*?<img[^>]+src="([^"]+)"/);
      if (coverMatch !== null && coverMatch.length > 1) {
        const rawCover: string = coverMatch[1];
        if (!rawCover.includes('no_img')) {
          b.coverUrl = HtmlParser.normalizeImageUrl(rawCover, webBase);
        }
      }

      const contentMatch: RegExpMatchArray | null = chunk.match(/<div class="content">([\s\S]*?)<\/div>/);
      if (contentMatch !== null && contentMatch.length > 1) {
        b.summary = HtmlParser.stripHtml(contentMatch[1]).replace(/\.\.\.\s*$/, '…');
      }

      const timeBlockMatch: RegExpMatchArray | null = chunk.match(/<div class="time">([\s\S]*?)<\/div>/);
      const timeBlockText: string = timeBlockMatch !== null && timeBlockMatch.length > 1
        ? HtmlParser.stripHtml(timeBlockMatch[1])
        : '';

      const authorMatch: RegExpMatchArray | null = timeBlockMatch !== null && timeBlockMatch.length > 1
        ? timeBlockMatch[1].match(/<a[^>]+href="\/user\/[^"]*"[^>]*>([\s\S]*?)<\/a>/)
        : null;
      if (authorMatch !== null && authorMatch.length > 1) {
        b.authorName = HtmlParser.stripHtml(authorMatch[1]);
      }

      const subjMatch: RegExpMatchArray | null = chunk.match(/<a[^>]+href="\/subject\/(\d+)"[^>]*>([\s\S]*?)<\/a>/);
      if (subjMatch !== null && subjMatch.length > 2) {
        const sid: number = Number.parseInt(subjMatch[1], 10);
        b.subjectId = Number.isNaN(sid) ? 0 : sid;
        b.subjectTitle = HtmlParser.stripHtml(subjMatch[2]);
      }

      const replyMatch: RegExpMatchArray | null = timeBlockText.match(/(\d+\s*回复)/);
      if (replyMatch !== null && replyMatch.length > 1) {
        b.replyText = replyMatch[1].trim();
      }

      const timeMatch: RegExpMatchArray | null = timeBlockText.match(/(\d{4}-\d{1,2}-\d{1,2}(?:\s+\d{1,2}:\d{2})?|\d+\s*(?:秒|分钟|小时|天|周|个月|月|年|s|m|h|d|w|mo|y)[^·<]{0,6}前)/i);
      if (timeMatch !== null && timeMatch.length > 1) {
        b.timeText = timeMatch[1].trim();
      }

      if (b.title.length > 0) {
        blogs.push(b);
      }
    }
    return blogs;
  }

  static parseChannelFeatured(html: string, slug: string, webBase: string = ApiConstants.WEB_BASE): ChannelFeaturedItem[] {
    const items: ChannelFeaturedItem[] = [];
    const typeCode: number = ChannelMeta.slugToTypeCode(slug);
    const featIdx: number = html.indexOf('featuredItems');
    if (featIdx < 0) {
      return items;
    }
    const section: string = html.substring(featIdx, Math.min(html.length, featIdx + 36000));
    const chunks: string[] = section.split('<div class="mainItem">');
    for (let i: number = 1; i < chunks.length && items.length < 15; i++) {
      const chunk: string = chunks[i];
      const aMatch: RegExpMatchArray | null = chunk.match(/<a[^>]+href="\/subject\/(\d+)"[^>]*title="([^"]*)"/);
      if (aMatch === null || aMatch.length < 3) {
        continue;
      }
      const sid: number = Number.parseInt(aMatch[1], 10);
      if (Number.isNaN(sid) || sid <= 0) {
        continue;
      }
      const item: ChannelFeaturedItem = new ChannelFeaturedItem();
      item.subjectId = sid;
      item.subjectType = typeCode;
      item.name = HtmlParser.decodeEntities(aMatch[2]).trim();

      const imgMatch: RegExpMatchArray | null = chunk.match(/background-image:\s*url\(['"]?([^'")]+)['"]?\)/);
      if (imgMatch !== null && imgMatch.length > 1) {
        item.coverUrl = HtmlParser.normalizeImageUrl(imgMatch[1], webBase);
      }

      const followMatch: RegExpMatchArray | null = chunk.match(/<small class="grey">([\s\S]*?)<\/small>/);
      if (followMatch !== null && followMatch.length > 1) {
        item.followText = HtmlParser.stripHtml(followMatch[1]);
      }

      items.push(item);
    }
    return items;
  }

  static parseChannelFriends(html: string, webBase: string = ApiConstants.WEB_BASE): ChannelFriendActivityItem[] {
    const items: ChannelFriendActivityItem[] = [];
    const ulMatch: RegExpMatchArray | null = html.match(/<ul[^>]*class="[^"]*coversSmall[^"]*"[^>]*>([\s\S]*?)<\/ul>/);
    if (ulMatch === null || ulMatch.length < 2) {
      return items;
    }
    const liRegex: RegExp = /<li[^>]*>([\s\S]*?)<\/li>/g;
    let m: RegExpExecArray | null = liRegex.exec(ulMatch[1]);
    while (m !== null && items.length < 20) {
      const block: string = m[1];
      const subjMatch: RegExpMatchArray | null = block.match(/<a[^>]+href="\/subject\/(\d+)"[^>]*title="([^"]*)"/);
      if (subjMatch !== null && subjMatch.length > 2) {
        const sid: number = Number.parseInt(subjMatch[1], 10);
        if (!Number.isNaN(sid) && sid > 0) {
          const item: ChannelFriendActivityItem = new ChannelFriendActivityItem();
          item.subjectId = sid;
          item.subjectName = HtmlParser.decodeEntities(subjMatch[2]).trim();
          const imgMatch: RegExpMatchArray | null = block.match(/<img[^>]+src="([^"]+)"/);
          if (imgMatch !== null && imgMatch.length > 1 && !imgMatch[1].includes('no_img')) {
            item.coverUrl = HtmlParser.normalizeImageUrl(imgMatch[1], webBase);
          }
          const userMatch: RegExpMatchArray | null = block.match(/<a[^>]+href="\/user\/([^"]+)"[^>]*class="l"[^>]*>([\s\S]*?)<\/a>/);
          if (userMatch !== null && userMatch.length > 2) {
            item.userId = userMatch[1].trim();
            item.userName = HtmlParser.stripHtml(userMatch[2]);
          }
          const infoMatch: RegExpMatchArray | null = block.match(/<p class="info">([\s\S]*?)<\/p>/);
          if (infoMatch !== null && infoMatch.length > 1) {
            let act: string = HtmlParser.stripHtml(infoMatch[1]);
            if (item.userName.length > 0 && act.startsWith(item.userName)) {
              act = act.substring(item.userName.length).trim();
            }
            item.actionText = act;
          }
          items.push(item);
        }
      }
      m = liRegex.exec(ulMatch[1]);
    }
    return items;
  }

  static parseChannelDiscuss(html: string, webBase: string = ApiConstants.WEB_BASE): ChannelDiscussItem[] {
    const items: ChannelDiscussItem[] = [];
    const tableMatch: RegExpMatchArray | null = html.match(/<table[^>]*class="topic_list"[^>]*>([\s\S]*?)<\/table>/);
    if (tableMatch === null || tableMatch.length < 2) {
      return items;
    }
    const trRegex: RegExp = /<tr[^>]*>([\s\S]*?)<\/tr>/g;
    let m: RegExpExecArray | null = trRegex.exec(tableMatch[1]);
    while (m !== null && items.length < 20) {
      const row: string = m[1];
      const topicMatch: RegExpMatchArray | null = row.match(/<a[^>]+href="\/subject\/topic\/(\d+)"[^>]*class="l"[^>]*>([\s\S]*?)<\/a>/);
      if (topicMatch !== null && topicMatch.length > 2) {
        const d: ChannelDiscussItem = new ChannelDiscussItem();
        d.topicId = topicMatch[1];
        d.topicType = 'subject';
        d.title = HtmlParser.stripHtml(topicMatch[2]);
        d.webUrl = `${webBase}/rakuen/topic/subject/${d.topicId}`;

        const repMatch: RegExpMatchArray | null = row.match(/<small class="grey">\(\+?(\d+)\)<\/small>/);
        if (repMatch !== null && repMatch.length > 1) {
          const parsedRep: number = Number.parseInt(repMatch[1], 10);
          d.replyCount = Number.isNaN(parsedRep) ? 0 : parsedRep;
        }
        const subjMatch: RegExpMatchArray | null = row.match(/<small class="feed">[\s\S]*?<a[^>]+href="\/subject\/(\d+)"[^>]*>([\s\S]*?)<\/a>/);
        if (subjMatch !== null && subjMatch.length > 2) {
          const sid: number = Number.parseInt(subjMatch[1], 10);
          d.subjectId = Number.isNaN(sid) ? 0 : sid;
          d.subjectTitle = HtmlParser.stripHtml(subjMatch[2]).replace(/^"+|"+$/g, '').trim();
        }
        const userMatch: RegExpMatchArray | null = row.match(/align="right"[^>]*>[\s\S]*?<a[^>]+href="\/user\/[^"]*"[^>]*>([\s\S]*?)<\/a>/);
        if (userMatch !== null && userMatch.length > 1) {
          d.userName = HtmlParser.stripHtml(userMatch[1]);
        }
        const timeMatch: RegExpMatchArray | null = row.match(/align="right"[^>]*>[\s\S]*?<small class="grey">([\s\S]*?)<\/small>/);
        if (timeMatch !== null && timeMatch.length > 1) {
          d.timeText = HtmlParser.stripHtml(timeMatch[1]);
        }
        if (d.title.length > 0) {
          items.push(d);
        }
      }
      m = trRegex.exec(tableMatch[1]);
    }
    return items;
  }

  static parseChannelTags(html: string, maxItems: number = 36): ChannelTagItem[] {
    const tags: ChannelTagItem[] = [];
    const seen: Set<string> = new Set<string>();
    const tagRegex: RegExp = /<a[^>]+href="\/[a-z]+\/tag\/[^"]+"[^>]*class="[^"]*level(\d+)[^"]*"[^>]*>([\s\S]*?)<\/a>/g;
    let m: RegExpExecArray | null = tagRegex.exec(html);
    while (m !== null && tags.length < maxItems) {
      const levelVal: number = Number.parseInt(m[1], 10);
      const name: string = HtmlParser.stripHtml(m[2]);
      if (name.length > 0 && !seen.has(name)) {
        seen.add(name);
        const item: ChannelTagItem = new ChannelTagItem();
        item.name = name;
        item.level = Number.isNaN(levelVal) ? 8 : levelVal;
        tags.push(item);
      }
      m = tagRegex.exec(html);
    }
    return tags;
  }

  static parseChannelPage(html: string, slug: string, webBase: string = ApiConstants.WEB_BASE): ChannelPageData {
    const data: ChannelPageData = new ChannelPageData();
    data.slug = slug;
    data.rank = HtmlParser.parseChannelFeatured(html, slug, webBase);
    data.friends = HtmlParser.parseChannelFriends(html, webBase);
    data.blogs = HtmlParser.parseBlogList(html, webBase, 12);
    data.discuss = HtmlParser.parseChannelDiscuss(html, webBase);
    data.tags = HtmlParser.parseChannelTags(html, 40);
    return data;
  }

  static parseCatalogList(html: string, webBase: string = ApiConstants.WEB_BASE): CatalogItem[] {
    const items: CatalogItem[] = [];
    const idxStart: number = html.indexOf('id="timeline"');
    if (idxStart < 0) {
      return items;
    }
    const section: string = html.substring(idxStart);
    const chunks: string[] = section.split('<li id="item_');
    for (let i: number = 1; i < chunks.length && items.length < 40; i++) {
      const chunk: string = chunks[i];
      const idMatch: RegExpMatchArray | null = chunk.match(/^(\d+)"/);
      if (idMatch === null) {
        continue;
      }
      const cat: CatalogItem = new CatalogItem();
      cat.id = idMatch[1];
      cat.webUrl = `${webBase}/index/${cat.id}`;

      const titleMatch: RegExpMatchArray | null = chunk.match(/<h3>([\s\S]*?)<\/h3>/);
      if (titleMatch !== null && titleMatch.length > 1) {
        cat.title = HtmlParser.stripHtml(titleMatch[1]);
      }

      const avMatch: RegExpMatchArray | null = chunk.match(/background-image:\s*url\(['"]?([^'")]+)['"]?\)/);
      if (avMatch !== null && avMatch.length > 1) {
        cat.authorAvatar = HtmlParser.normalizeImageUrl(avMatch[1], webBase);
      }

      const userMatch: RegExpMatchArray | null = chunk.match(/<span class="time[^"]*">[\s\S]*?<a[^>]+href="\/user\/[^"]*"[^>]*>([\s\S]*?)<\/a>/);
      if (userMatch !== null && userMatch.length > 1) {
        cat.authorName = HtmlParser.stripHtml(userMatch[1]);
      }

      const timeMatch: RegExpMatchArray | null = chunk.match(/<span class="tip_j">([\s\S]*?)<\/span>/);
      if (timeMatch !== null && timeMatch.length > 1) {
        cat.createdAt = HtmlParser.stripHtml(timeMatch[1]);
      }

      const numMatches: RegExpMatchArray | null = chunk.match(/<span class="num">(\d+)<\/span>/g);
      if (numMatches !== null) {
        let total: number = 0;
        for (let j: number = 0; j < numMatches.length; j++) {
          const nm: RegExpMatchArray | null = numMatches[j].match(/(\d+)/);
          if (nm !== null && nm.length > 1) {
            const val: number = Number.parseInt(nm[1], 10);
            if (!Number.isNaN(val)) {
              total += val;
            }
          }
        }
        cat.itemCount = total;
      }

      if (cat.title.length > 0) {
        items.push(cat);
      }
    }
    return items;
  }

  static parseGroupList(html: string, webBase: string = ApiConstants.WEB_BASE): GroupItem[] {
    const groups: GroupItem[] = [];
    const seen: Set<string> = new Set<string>();
    const ulIdx: number = html.indexOf('class="groupsLarge"');
    const section: string = ulIdx >= 0 ? html.substring(ulIdx) : html;
    const liRegex: RegExp = /<li>([\s\S]*?)<\/li>/g;
    let m: RegExpExecArray | null = liRegex.exec(section);
    while (m !== null && groups.length < 48) {
      const block: string = m[1];
      const linkMatch: RegExpMatchArray | null = block.match(/<a[^>]+href="\/group\/([a-zA-Z0-9_]+)"[^>]*title="([^"]*)"/);
      if (linkMatch !== null && linkMatch.length > 2) {
        const slug: string = linkMatch[1];
        if (!seen.has(slug)) {
          seen.add(slug);
          const g: GroupItem = new GroupItem();
          g.slug = slug;
          g.name = HtmlParser.decodeEntities(linkMatch[2]).trim();
          g.webUrl = `${webBase}/group/${slug}`;
          const imgMatch: RegExpMatchArray | null = block.match(/<img[^>]+src="([^"]+)"/);
          if (imgMatch !== null && imgMatch.length > 1) {
            g.iconUrl = HtmlParser.normalizeImageUrl(imgMatch[1], webBase);
          }
          const memberMatch: RegExpMatchArray | null = block.match(/<small class="feed">([\s\S]*?)<\/small>/);
          if (memberMatch !== null && memberMatch.length > 1) {
            g.memberText = HtmlParser.stripHtml(memberMatch[1]);
          }
          groups.push(g);
        }
      }
      m = liRegex.exec(section);
    }
    return groups;
  }

  static parseTagCloud(html: string, maxItems: number = 120): ChannelTagItem[] {
    const tags: ChannelTagItem[] = [];
    const listIdx: number = html.indexOf('id="tagList"');
    if (listIdx < 0) {
      return tags;
    }
    const section: string = html.substring(listIdx);
    const regex: RegExp = /<a[^>]+href="\/[a-z]+\/tag\/[^"]+"[^>]*class="[^"]*level(\d+)[^"]*"[^>]*>([\s\S]*?)<\/a>(?:\s*<small class="grey">\((\d+)\)<\/small>)?/g;
    let m: RegExpExecArray | null = regex.exec(section);
    while (m !== null && tags.length < maxItems) {
      const levelVal: number = Number.parseInt(m[1], 10);
      const name: string = HtmlParser.stripHtml(m[2]);
      const cntVal: number = m[3] !== undefined ? Number.parseInt(m[3], 10) : 0;
      if (name.length > 0) {
        const item: ChannelTagItem = new ChannelTagItem();
        item.name = name;
        item.level = Number.isNaN(levelVal) ? 8 : levelVal;
        item.count = Number.isNaN(cntVal) ? 0 : cntVal;
        tags.push(item);
      }
      m = regex.exec(section);
    }
    return tags;
  }

  static parseYearbook(html: string, webBase: string = ApiConstants.WEB_BASE): YearbookSection[] {
    const sections: YearbookSection[] = [];
    const chunks: string[] = html.split('<div class="section-title');
    for (let i: number = 1; i < chunks.length && sections.length < 18; i++) {
      const chunk: string = chunks[i];
      if (!chunk.includes('rate-item')) {
        continue;
      }
      const titleMatch: RegExpMatchArray | null = chunk.match(/<span>([\s\S]*?)<\/span>/);
      const subMatch: RegExpMatchArray | null = chunk.match(/<small>([\s\S]*?)<\/small>/);
      const secTitle: string = titleMatch !== null && titleMatch.length > 1 ? HtmlParser.stripHtml(titleMatch[1]) : '';
      const secSub: string = subMatch !== null && subMatch.length > 1 ? HtmlParser.stripHtml(subMatch[1]) : '';
      if (secTitle.length === 0) {
        continue;
      }
      const items: YearbookItem[] = [];
      const seen: Set<number> = new Set<number>();
      const itemRegex: RegExp = /<li[^>]*class="rate-item"[^>]*>([\s\S]*?)<\/li>/g;
      let im: RegExpExecArray | null = itemRegex.exec(chunk);
      while (im !== null && items.length < 24) {
        const block: string = im[1];
        const sidMatch: RegExpMatchArray | null = block.match(/href="\/subject\/(\d+)"/);
        if (sidMatch !== null && sidMatch.length > 1) {
          const sid: number = Number.parseInt(sidMatch[1], 10);
          if (!Number.isNaN(sid) && sid > 0 && !seen.has(sid)) {
            seen.add(sid);
            const yi: YearbookItem = new YearbookItem();
            yi.subjectId = sid;
            const tMatch: RegExpMatchArray | null = block.match(/class="rate-title">([\s\S]*?)<\/span>/);
            if (tMatch !== null && tMatch.length > 1) {
              yi.title = HtmlParser.stripHtml(tMatch[1]);
            } else {
              const altMatch: RegExpMatchArray | null = block.match(/title="([^"]+)"/);
              if (altMatch !== null && altMatch.length > 1) {
                yi.title = HtmlParser.decodeEntities(altMatch[1]).trim();
              }
            }
            const dSrcMatch: RegExpMatchArray | null = block.match(/data-src="([^"]+)"/);
            if (dSrcMatch !== null && dSrcMatch.length > 1) {
              yi.coverUrl = HtmlParser.normalizeImageUrl(dSrcMatch[1], webBase);
            } else {
              const srcMatch: RegExpMatchArray | null = block.match(/<img[^>]+src="(?!data:)([^"]+)"/);
              if (srcMatch !== null && srcMatch.length > 1) {
                yi.coverUrl = HtmlParser.normalizeImageUrl(srcMatch[1], webBase);
              }
            }
            const rMatch: RegExpMatchArray | null = block.match(/class="rate-rank">([\s\S]*?)<\/span>/);
            if (rMatch !== null && rMatch.length > 1) {
              yi.rankText = HtmlParser.stripHtml(rMatch[1]);
            }
            const scMatch: RegExpMatchArray | null = block.match(/class="rate-score[^"]*">([\s\S]*?)<\/span>/);
            if (scMatch !== null && scMatch.length > 1) {
              yi.scoreText = HtmlParser.stripHtml(scMatch[1]);
            }
            if (yi.title.length > 0) {
              items.push(yi);
            }
          }
        }
        im = itemRegex.exec(chunk);
      }
      if (items.length > 0) {
        const sec: YearbookSection = new YearbookSection();
        sec.title = secTitle;
        sec.subtitle = secSub;
        sec.items = items;
        sections.push(sec);
      }
    }
    return sections;
  }

  static parseBlogDetail(
    html: string,
    blogId: string,
    webBase: string = ApiConstants.WEB_BASE
  ): BlogDetailData {
    const d: BlogDetailData = new BlogDetailData();
    d.id = blogId;
    d.webUrl = `${webBase}/blog/${blogId}`;

    const h1Match: RegExpMatchArray | null = html.match(/<h1[^>]*>([\s\S]*?)<\/h1>/);
    if (h1Match !== null && h1Match.length > 1) {
      d.title = HtmlParser.stripHtml(h1Match[1]);
    }

    const contentHtml: string = RichContentParser.extractBalancedTagInner(
      html,
      /<div[^>]*id="entry_content"[^>]*>/i,
      'div'
    );
    d.contentHtml = contentHtml;
    d.content = RichContentParser.toPlainText(contentHtml);

    const likesMap: Map<string, ReactionItem[]> = RichContentParser.parseDataLikesListScript(html, webBase);
    const entryStart: number = html.search(/<div[^>]*id="entry_content"[^>]*>/i);
    const commentStart: number = html.indexOf('id="comment_list"');
    const blogSection: string = entryStart >= 0
      ? html.substring(entryStart, commentStart > entryStart ? commentStart : html.length)
      : (commentStart > 0 ? html.substring(0, commentStart) : html);
    const blogGridReactions: ReactionItem[] = RichContentParser.parseReactionsGrid(blogSection, webBase);
    const blogMergedReactions: ReactionItem[] = RichContentParser.mergeReactions(blogGridReactions, likesMap.get(blogId));
    if (blogMergedReactions.length > 0) {
      d.reactions = blogMergedReactions;
    }

    const avMatch: RegExpMatchArray | null = html.match(/class="re_info[\s\S]{0,600}background-image:\s*url\(['"]?([^'")]+)['"]?\)/);
    if (avMatch !== null && avMatch.length > 1) {
      d.authorAvatar = HtmlParser.normalizeImageUrl(avMatch[1], webBase);
    }

    const userMatch: RegExpMatchArray | null = html.match(/<div[^>]*class="[^"]*re_info[^"]*"[^>]*>[\s\S]{0,300}<a[^>]+href="\/user\/[^"]*"[^>]*>([\s\S]*?)<\/a>/);
    if (userMatch !== null && userMatch.length > 1) {
      d.authorName = HtmlParser.stripHtml(userMatch[1]);
    }

    const dateMatch: RegExpMatchArray | null = html.match(/(\d{4}-\d{1,2}-\d{1,2}\s+\d{1,2}:\d{2})/);
    if (dateMatch !== null && dateMatch.length > 1) {
      d.createdAt = dateMatch[1];
    }

    const relMatch: RegExpMatchArray | null = html.match(/<a[^>]+href="\/subject\/(\d+)"[^>]*class="l"[^>]*>([\s\S]*?)<\/a>/);
    if (relMatch !== null && relMatch.length > 2) {
      const sid: number = Number.parseInt(relMatch[1], 10);
      d.subjectId = Number.isNaN(sid) ? 0 : sid;
      d.subjectTitle = HtmlParser.stripHtml(relMatch[2]);
    }

    d.replies = HtmlParser.parseCommentFloors(html, webBase, 100);
    return d;
  }

  static parseGroupDetail(
    html: string,
    groupSlug: string,
    webBase: string = ApiConstants.WEB_BASE
  ): GroupDetailData {
    const g: GroupDetailData = new GroupDetailData();
    g.slug = groupSlug;
    g.webUrl = `${webBase}/group/${groupSlug}`;

    const h1Match: RegExpMatchArray | null = html.match(/<h1[^>]*>([\s\S]*?)<\/h1>/);
    if (h1Match !== null && h1Match.length > 1) {
      g.name = HtmlParser.stripHtml(h1Match[1]);
    }

    const boxMatch: RegExpMatchArray | null = html.match(/<div[^>]*class="grp_box"[^>]*>([\s\S]*?)<\/div>\s*<\/div>/);
    if (boxMatch !== null && boxMatch.length > 1) {
      const boxHtml: string = boxMatch[1];
      const imgMatch: RegExpMatchArray | null = boxHtml.match(/<img[^>]+src="([^"]+)"/);
      if (imgMatch !== null && imgMatch.length > 1) {
        g.iconUrl = HtmlParser.normalizeImageUrl(imgMatch[1], webBase);
      }
      const tipMatch: RegExpMatchArray | null = boxHtml.match(/<span class="tip">([\s\S]*?)<\/span>/);
      if (tipMatch !== null && tipMatch.length > 1) {
        g.description = HtmlParser.stripHtml(tipMatch[1]);
      }
    }

    const memberMatch: RegExpMatchArray | null = html.match(/(\d+\s*位成员)/);
    if (memberMatch !== null && memberMatch.length > 1) {
      g.memberText = memberMatch[1].trim();
    }

    const tableMatch: RegExpMatchArray | null = html.match(/<table[^>]*class="topic_list"[^>]*>([\s\S]*?)<\/table>/);
    if (tableMatch !== null && tableMatch.length > 1) {
      const trRegex: RegExp = /<tr[^>]*class="topic[^"]*"[^>]*>([\s\S]*?)<\/tr>/g;
      let m: RegExpExecArray | null = trRegex.exec(tableMatch[1]);
      while (m !== null && g.topics.length < 40) {
        const row: string = m[1];
        const tMatch: RegExpMatchArray | null = row.match(/<a[^>]+href="\/group\/topic\/(\d+)"[^>]*class="l"[^>]*>([\s\S]*?)<\/a>/);
        if (tMatch !== null && tMatch.length > 2) {
          const item: GroupTopicSummary = new GroupTopicSummary();
          item.topicId = tMatch[1];
          item.title = HtmlParser.stripHtml(tMatch[2]);
          item.webUrl = `${webBase}/rakuen/topic/group/${item.topicId}`;
          const aMatch: RegExpMatchArray | null = row.match(/class="author"[^>]*>[\s\S]*?<a[^>]*>([\s\S]*?)<\/a>/);
          if (aMatch !== null && aMatch.length > 1) {
            item.authorName = HtmlParser.stripHtml(aMatch[1]);
          }
          const pMatch: RegExpMatchArray | null = row.match(/class="posts"[^>]*>\s*(\d+)/);
          if (pMatch !== null && pMatch.length > 1) {
            const cnt: number = Number.parseInt(pMatch[1], 10);
            item.replyCount = Number.isNaN(cnt) ? 0 : cnt;
          }
          const timeMatch: RegExpMatchArray | null = row.match(/class="time"[^>]*>([\s\S]*?)<\/small>/);
          if (timeMatch !== null && timeMatch.length > 1) {
            item.lastPostTime = HtmlParser.stripHtml(timeMatch[1]);
          }
          if (item.title.length > 0) {
            g.topics.push(item);
          }
        }
        m = trRegex.exec(tableMatch[1]);
      }
    }
    return g;
  }

  static parseSubjectBlogs(html: string, webBase: string = ApiConstants.WEB_BASE, maxItems: number = 15): ChannelBlogItem[] {
    return HtmlParser.parseBlogList(html, webBase, maxItems);
  }

  static parseSubjectTopics(html: string, webBase: string = ApiConstants.WEB_BASE, maxItems: number = 20): SubjectTopicItem[] {
    const items: SubjectTopicItem[] = [];
    const boardIdx: number = html.indexOf('name="subject_board"');
    const searchFrom: number = boardIdx >= 0 ? boardIdx : 0;
    const tableIdx: number = html.indexOf('class="topic_list"', searchFrom);
    if (tableIdx < 0) {
      return items;
    }
    const tableEnd: number = html.indexOf('</table>', tableIdx);
    const tableHtml: string = tableEnd > tableIdx
      ? html.substring(tableIdx, tableEnd)
      : html.substring(tableIdx, Math.min(html.length, tableIdx + 30000));
    const unlimited: boolean = maxItems <= 0;
    const trRegex: RegExp = /<tr[^>]*>([\s\S]*?)<\/tr>/g;
    let m: RegExpExecArray | null = trRegex.exec(tableHtml);
    while (m !== null && (unlimited || items.length < maxItems)) {
      const row: string = m[1];
      const topicMatch: RegExpMatchArray | null = row.match(/<a[^>]+href="\/subject\/topic\/(\d+)"[^>]*class="l"[^>]*>([\s\S]*?)<\/a>/);
      if (topicMatch !== null && topicMatch.length > 2) {
        const item: SubjectTopicItem = new SubjectTopicItem();
        item.topicId = topicMatch[1];
        item.title = HtmlParser.stripHtml(topicMatch[2]);
        item.webUrl = `${webBase}/rakuen/topic/subject/${item.topicId}`;

        const userMatch: RegExpMatchArray | null = row.match(/<a[^>]+href="\/user\/[^"]*"[^>]*>([\s\S]*?)<\/a>/);
        if (userMatch !== null && userMatch.length > 1) {
          item.authorName = HtmlParser.stripHtml(userMatch[1]);
        }

        const repMatch: RegExpMatchArray | null = row.match(/(\d+)\s*repl(?:y|ies)|\+?(\d+)\s*回复/i);
        if (repMatch !== null) {
          const rawNum: string = repMatch[1] !== undefined ? repMatch[1] : (repMatch[2] ?? '0');
          const parsedRep: number = Number.parseInt(rawNum, 10);
          item.replyCount = Number.isNaN(parsedRep) ? 0 : parsedRep;
        }

        const timeMatch: RegExpMatchArray | null = row.match(/(\d{4}-\d{1,2}-\d{1,2})/);
        if (timeMatch !== null && timeMatch.length > 1) {
          item.timeText = timeMatch[1];
        }

        if (item.title.length > 0) {
          items.push(item);
        }
      }
      m = trRegex.exec(tableHtml);
    }
    return items;
  }

  static parseCatalogDetail(
    html: string,
    catalogId: string,
    webBase: string = ApiConstants.WEB_BASE
  ): CatalogDetailData {
    const data: CatalogDetailData = new CatalogDetailData();
    data.id = catalogId;
    data.webUrl = `${webBase}/index/${catalogId}`;

    const h1Match: RegExpMatchArray | null = html.match(/<h1[^>]*>([\s\S]*?)<\/h1>/);
    if (h1Match !== null && h1Match.length > 1) {
      data.title = HtmlParser.stripHtml(h1Match[1]);
    }
    const listIdx: number = html.indexOf('id="browserItemList"');
    if (listIdx >= 0) {
      const section: string = html.substring(listIdx);
      const chunks: string[] = section.split('<li id="item_');
      for (let i: number = 1; i < chunks.length && data.subjects.length < 40; i++) {
        const chunk: string = chunks[i];
        const sidMatch: RegExpMatchArray | null = chunk.match(/^(\d+)"/);
        if (sidMatch === null) {
          continue;
        }
        const sid: number = Number.parseInt(sidMatch[1], 10);
        if (Number.isNaN(sid) || sid <= 0) {
          continue;
        }
        const s: SubjectItem = new SubjectItem();
        s.id = sid;
        const nameMatch: RegExpMatchArray | null = chunk.match(/<a[^>]+href="\/subject\/\d+"[^>]*class="l"[^>]*>([\s\S]*?)<\/a>/);
        if (nameMatch !== null && nameMatch.length > 1) {
          s.nameCn = HtmlParser.stripHtml(nameMatch[1]);
        }
        const subMatch: RegExpMatchArray | null = chunk.match(/<small class="grey">([\s\S]*?)<\/small>/);
        if (subMatch !== null && subMatch.length > 1) {
          s.name = HtmlParser.stripHtml(subMatch[1]);
        }
        const imgMatch: RegExpMatchArray | null = chunk.match(/<img[^>]+src="([^"]+)"/);
        if (imgMatch !== null && imgMatch.length > 1) {
          s.coverUrl = HtmlParser.normalizeImageUrl(imgMatch[1], webBase);
        }
        if (s.nameCn.length > 0 || s.name.length > 0) {
          data.subjects.push(s);
        }
      }
      data.totalCount = data.subjects.length;
    }
    return data;
  }
}