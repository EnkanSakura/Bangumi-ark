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
  RakuenTopicItem,
  SubjectCommentItem,
  SubjectItem,
  SubjectTopicItem,
  TimelineEventItem,
  TopicDetailData,
  TopicReplyItem,
  YearbookItem,
  YearbookSection
} from '../model/BangumiModels';
import { ApiConstants, ChannelMeta } from '../common/Constants';

export class HtmlParser {
  static normalizeImageUrl(raw: string, webBase: string = ApiConstants.WEB_BASE): string {
    const trimmed: string = raw.trim();
    if (trimmed.length === 0) {
      return '';
    }
    if (trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('http://')) {
      return `https://${trimmed.substring(7)}`;
    }
    if (trimmed.startsWith('//')) {
      return `https:${trimmed}`;
    }
    if (trimmed.startsWith('/')) {
      return `${webBase}${trimmed}`;
    }
    return trimmed;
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

      // Main floor uses <div class="message"> while sub-reply uses <div class="cmt_sub_content">
      let contentHtml: string = '';
      const subMatch: RegExpMatchArray | null = chunk.match(/<div class="cmt_sub_content">([\s\S]*?)<\/div>/);
      if (reply.isSubReply && subMatch !== null && subMatch.length > 1) {
        contentHtml = subMatch[1];
      } else {
        const msgMatch: RegExpMatchArray | null = chunk.match(/<div class="message[^"]*">([\s\S]*?)<\/div>/);
        if (msgMatch !== null && msgMatch.length > 1) {
          contentHtml = msgMatch[1];
        }
      }
      reply.content = HtmlParser.stripHtml(contentHtml);

      if (reply.content.length > 0) {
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
      const opBody: RegExpMatchArray | null = opHtml.match(/<div class="topic_content">([\s\S]*?)<\/div>/);
      if (opBody !== null && opBody.length > 1) {
        detail.content = HtmlParser.stripHtml(opBody[1]);
      }
    }

    detail.replies = HtmlParser.parseCommentFloors(html, webBase, 80);
    return detail;
  }

  static parseEpisodeReplies(html: string, webBase: string = ApiConstants.WEB_BASE): TopicReplyItem[] {
    return HtmlParser.parseCommentFloors(html, webBase, 100);
  }

  static parseTimelineEvents(html: string, webBase: string = ApiConstants.WEB_BASE): TimelineEventItem[] {
    const events: TimelineEventItem[] = [];
    const liRegex: RegExp = /<li id="tml_(\d+)"[^>]*>([\s\S]*?)<\/li>/g;
    let match: RegExpExecArray | null = liRegex.exec(html);
    while (match !== null && events.length < 40) {
      const tmlId: string = match[1];
      const block: string = match[2];
      const item: TimelineEventItem = new TimelineEventItem();
      item.id = tmlId;

      const avMatch: RegExpMatchArray | null = block.match(/background-image:url\('([^']+)'\)/);
      if (avMatch !== null && avMatch.length > 1) {
        item.userAvatar = HtmlParser.normalizeImageUrl(avMatch[1], webBase);
      }

      const infoMatch: RegExpMatchArray | null = block.match(/<span class="info[^"]*">([\s\S]*?)(?=<div class="card|<div class="collectInfo|<div class="quote|<p class="date"|<\/span>)/);
      if (infoMatch !== null && infoMatch.length > 1) {
        const infoHtml: string = infoMatch[1];
        const userLink: RegExpMatchArray | null = infoHtml.match(/<a[^>]+href="[^"]*\/user\/[^"]*"[^>]*>([\s\S]*?)<\/a>/);
        if (userLink !== null && userLink.length > 1) {
          item.userName = HtmlParser.stripHtml(userLink[1]);
        }
        const cleanedAction: string = HtmlParser.stripHtml(infoHtml);
        if (item.userName.length > 0 && cleanedAction.startsWith(item.userName)) {
          item.actionText = cleanedAction.substring(item.userName.length).trim();
        } else {
          item.actionText = cleanedAction;
        }
      }

      const subjIdMatch: RegExpMatchArray | null = block.match(/\/subject\/(\d+)/);
      if (subjIdMatch !== null && subjIdMatch.length > 1) {
        const sid: number = Number.parseInt(subjIdMatch[1], 10);
        item.subjectId = Number.isNaN(sid) ? 0 : sid;
      }

      const subjCnMatch: RegExpMatchArray | null = block.match(/data-subject-name-cn="([^"]+)"/);
      if (subjCnMatch !== null && subjCnMatch.length > 1) {
        item.subjectTitle = HtmlParser.decodeEntities(subjCnMatch[1]).trim();
      } else {
        const subjLinkMatch: RegExpMatchArray | null = block.match(/<a[^>]+href="[^"]*\/subject\/\d+"[^>]*>([\s\S]*?)<\/a>/);
        if (subjLinkMatch !== null && subjLinkMatch.length > 1) {
          const titleCandidate: string = HtmlParser.stripHtml(subjLinkMatch[1]);
          if (titleCandidate.length > 0) {
            item.subjectTitle = titleCandidate;
          }
        }
      }

      const coverMatch: RegExpMatchArray | null = block.match(/<img[^>]+src="([^"]*pic\/cover[^"]*)"/);
      if (coverMatch !== null && coverMatch.length > 1) {
        item.subjectCover = HtmlParser.normalizeImageUrl(coverMatch[1], webBase);
      }

      const quoteMatch: RegExpMatchArray | null = block.match(/<div class="(?:quote|comment)">([\s\S]*?)<\/div>/);
      if (quoteMatch !== null && quoteMatch.length > 1) {
        item.commentQuote = HtmlParser.stripHtml(quoteMatch[1]);
      }

      const tipMatch: RegExpMatchArray | null = block.match(/class="titleTip"[^>]*>([^<]+)<\/(?:span|a)>/);
      if (tipMatch !== null && tipMatch.length > 1) {
        item.timeText = HtmlParser.decodeEntities(tipMatch[1]).trim();
      } else {
        const dateMatch: RegExpMatchArray | null = block.match(/<p class="date">([\s\S]*?)<\/p>/);
        if (dateMatch !== null && dateMatch.length > 1) {
          item.timeText = HtmlParser.stripHtml(dateMatch[1]).replace(/·.*$/, '').trim();
        }
      }

      if (item.userName.length > 0 || item.actionText.length > 0) {
        events.push(item);
      }
      match = liRegex.exec(html);
    }
    return events;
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

    const contentMatch: RegExpMatchArray | null = html.match(/<div[^>]*id="entry_content"[^>]*>([\s\S]*?)<\/div>/);
    if (contentMatch !== null && contentMatch.length > 1) {
      d.content = HtmlParser.stripHtml(contentMatch[1]);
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
    const trRegex: RegExp = /<tr[^>]*>([\s\S]*?)<\/tr>/g;
    let m: RegExpExecArray | null = trRegex.exec(tableHtml);
    while (m !== null && items.length < maxItems) {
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