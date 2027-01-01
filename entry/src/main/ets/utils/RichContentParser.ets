import { ApiConstants } from '../common/Constants';
import { ReactionItem } from '../model/BangumiModels';
import { ResponseCacheStore } from './ResponseCacheStore';

const MAX_QUOTE_DEPTH: number = 4;
const MAX_PARSE_CACHE_ENTRIES: number = 200;

export interface RichGalleryImage {
  previewUrl: string;
  originalUrl: string;
  title: string;
}

export interface RichLinkTarget {
  kind: string;
  id: number;
  slug: string;
  topicType: string;
  url: string;
}

export class RichInlineNode {
  /** Inline node kind: text, link, emoji, or br. */
  kind: string = 'text';
  text: string = '';
  href: string = '';
  imgUrl: string = '';
  alt: string = '';
  bold: boolean = false;
  italic: boolean = false;
  underline: boolean = false;
  strikethrough: boolean = false;
  color: string = '';
  fontSize: number = 0;
  masked: boolean = false;
  maskId: number = -1;
  isCode: boolean = false;
}

export class RichBlock {
  /** Block kind: paragraph, image, quote, code, list, or hr. */
  kind: string = 'paragraph';
  inlines: RichInlineNode[] = [];
  /** Horizontal alignment: start, center, or end. */
  align: string = 'start';
  imgUrl: string = '';
  originalImgUrl: string = '';
  imgAlt: string = '';
  imgHref: string = '';
  imgIndex: number = -1;
  codeText: string = '';
  children: RichBlock[] = [];
  listItems: RichBlock[][] = [];
  ordered: boolean = false;
}

export class RichContentDoc {
  blocks: RichBlock[] = [];
  galleryImages: RichGalleryImage[] = [];
  hasNonText: boolean = false;
}

interface InlineStyleState {
  bold: boolean;
  italic: boolean;
  underline: boolean;
  strikethrough: boolean;
  color: string;
  fontSize: number;
  href: string;
  maskId: number;
  isCode: boolean;
}

interface StyleFrame {
  tag: string;
  prev: InlineStyleState;
}

interface ParsedLikeJsonEntry {
  emoji?: string | number;
  total?: number;
  selected?: boolean;
  title?: string;
}

const NAMED_COLORS: Record<string, string> = {
  'black': '#000000',
  'white': '#FFFFFF',
  'red': '#D93025',
  'darkred': '#8B0000',
  'crimson': '#DC143C',
  'pink': '#E91E63',
  'hotpink': '#FF69B4',
  'deeppink': '#FF1493',
  'orange': '#E67C00',
  'darkorange': '#FF8C00',
  'gold': '#D4A017',
  'yellow': '#D4B200',
  'green': '#1E8E3E',
  'darkgreen': '#006400',
  'lime': '#43A047',
  'teal': '#00897B',
  'cyan': '#00ACC1',
  'blue': '#1A73E8',
  'darkblue': '#0D47A1',
  'navy': '#1A237E',
  'skyblue': '#29B6F6',
  'royalblue': '#4169E1',
  'purple': '#7E57C2',
  'violet': '#8E24AA',
  'magenta': '#C2185B',
  'brown': '#795548',
  'maroon': '#800000',
  'gray': '#757575',
  'grey': '#757575',
  'darkgray': '#555555',
  'darkgrey': '#555555',
  'lightgray': '#9E9E9E',
  'lightgrey': '#9E9E9E',
  'silver': '#9E9E9E'
};

const VOID_TAGS: Set<string> = new Set<string>([
  'br', 'hr', 'img', 'input', 'meta', 'link', 'source', 'area', 'base', 'col', 'embed', 'param', 'track', 'wbr'
]);

const SKIPPED_GROUP_SLUGS: Set<string> = new Set<string>([
  'topic', 'all', 'discover', 'my_reply', 'my_topics', 'my_groups', 'create'
]);

const parseCache: Map<string, RichContentDoc> = new Map<string, RichContentDoc>();

export class RichContentParser {
  static clearCache(): void {
    parseCache.clear();
  }

  static decodeEntities(text: string): string {
    if (!text.includes('&')) {
      return text;
    }
    return text
      .replace(/&nbsp;/gi, ' ')
      .replace(/&amp;/gi, '&')
      .replace(/&lt;/gi, '<')
      .replace(/&gt;/gi, '>')
      .replace(/&quot;/gi, '"')
      .replace(/&#039;/g, "'")
      .replace(/&#39;/g, "'")
      .replace(/&raquo;/gi, '»')
      .replace(/&laquo;/gi, '«')
      .replace(/&lsaquo;/gi, '‹')
      .replace(/&rsaquo;/gi, '›')
      .replace(/&mdash;/gi, '—')
      .replace(/&ndash;/gi, '–')
      .replace(/&hellip;/gi, '…')
      .replace(/&#x([0-9a-fA-F]+);/g, (_m: string, hex: string): string => {
        const cp: number = Number.parseInt(hex, 16);
        if (Number.isNaN(cp) || cp <= 0 || cp > 0x10FFFF) {
          return '';
        }
        return RichContentParser.codePointToString(cp);
      })
      .replace(/&#(\d+);/g, (_m: string, dec: string): string => {
        const cp: number = Number.parseInt(dec, 10);
        if (Number.isNaN(cp) || cp <= 0 || cp > 0x10FFFF) {
          return '';
        }
        return RichContentParser.codePointToString(cp);
      });
  }

  private static codePointToString(cp: number): string {
    try {
      if (cp <= 0xFFFF) {
        return String.fromCharCode(cp);
      }
      const adjusted: number = cp - 0x10000;
      const high: number = 0xD800 + (adjusted >> 10);
      const low: number = 0xDC00 + (adjusted & 0x3FF);
      return String.fromCharCode(high, low);
    } catch (e) {
      return '';
    }
  }

  /**
   * Extract the exact inner HTML of a container tag matching openTagRegex, properly balancing
   * nested tags of the same tagName (skips comments, quoted attributes, and self-closing tags).
   */
  static extractBalancedTagInner(html: string, openTagRegex: RegExp, tagName: string): string {
    const startMatch: RegExpExecArray | null = openTagRegex.exec(html);
    if (startMatch === null || startMatch.index === undefined) {
      return '';
    }
    const contentStart: number = startMatch.index + startMatch[0].length;
    const endIdx: number = RichContentParser.findMatchingCloseIndex(html, contentStart, tagName.toLowerCase());
    if (endIdx < 0) {
      return html.substring(contentStart);
    }
    return html.substring(contentStart, endIdx);
  }

  /**
   * Find the start index of the closing `</tagName>` balancing nested `<tagName>` tags
   * starting from `startPos` (immediately after the opening tag's `>`).
   */
  static findMatchingCloseIndex(html: string, startPos: number, lowerTag: string): number {
    const len: number = html.length;
    const tagLen: number = lowerTag.length;
    let depth: number = 1;
    let i: number = startPos;

    while (i < len) {
      const lt: number = html.indexOf('<', i);
      if (lt < 0) {
        return -1;
      }
      // HTML comment
      if (html.startsWith('<!--', lt)) {
        const commentEnd: number = html.indexOf('-->', lt + 4);
        i = commentEnd >= 0 ? commentEnd + 3 : len;
        continue;
      }
      const nextCh: string = lt + 1 < len ? html.charAt(lt + 1) : '';
      const isClose: boolean = nextCh === '/';
      const nameStart: number = isClose ? lt + 2 : lt + 1;
      if (nameStart + tagLen <= len) {
        const sliceLower: string = html.substring(nameStart, nameStart + tagLen).toLowerCase();
        if (sliceLower === lowerTag) {
          const afterChar: string = nameStart + tagLen < len ? html.charAt(nameStart + tagLen) : '';
          const isBoundary: boolean =
            afterChar === '' ||
            afterChar === '>' ||
            afterChar === '/' ||
            afterChar === ' ' ||
            afterChar === '\t' ||
            afterChar === '\n' ||
            afterChar === '\r';
          if (isBoundary) {
            const gt: number = RichContentParser.findTagCloseAngle(html, nameStart + tagLen);
            if (gt < 0) {
              return -1;
            }
            if (isClose) {
              depth -= 1;
              if (depth === 0) {
                return lt;
              }
            } else {
              // Check self-closing `<div .../>`
              let tailIdx: number = gt - 1;
              while (tailIdx > nameStart && (html.charAt(tailIdx) === ' ' || html.charAt(tailIdx) === '\t' ||
                html.charAt(tailIdx) === '\n' || html.charAt(tailIdx) === '\r')) {
                tailIdx -= 1;
              }
              if (html.charAt(tailIdx) !== '/') {
                depth += 1;
              }
            }
            i = gt + 1;
            continue;
          }
        }
      }
      // Skip past any other tag respecting quotes so `>` inside attributes doesn't confuse scanning
      const anyGt: number = RichContentParser.findTagCloseAngle(html, lt + 1);
      i = anyGt >= 0 ? anyGt + 1 : lt + 1;
    }
    return -1;
  }

  private static findTagCloseAngle(html: string, fromIdx: number): number {
    const len: number = html.length;
    let quote: string = '';
    for (let i: number = fromIdx; i < len; i++) {
      const ch: string = html.charAt(i);
      if (quote.length > 0) {
        if (ch === quote) {
          quote = '';
        }
      } else if (ch === '"' || ch === "'") {
        quote = ch;
      } else if (ch === '>') {
        return i;
      }
    }
    return -1;
  }

  static getAttr(attrs: string, name: string): string {
    const doubleRe: RegExp = new RegExp(`(?:^|\\s)${name}\\s*=\\s*"([^"]*)"`, 'i');
    const dm: RegExpMatchArray | null = attrs.match(doubleRe);
    if (dm !== null && dm.length > 1) {
      return RichContentParser.decodeEntities(dm[1]).trim();
    }
    const singleRe: RegExp = new RegExp(`(?:^|\\s)${name}\\s*=\\s*'([^']*)'`, 'i');
    const sm: RegExpMatchArray | null = attrs.match(singleRe);
    if (sm !== null && sm.length > 1) {
      return RichContentParser.decodeEntities(sm[1]).trim();
    }
    const bareRe: RegExp = new RegExp(`(?:^|\\s)${name}\\s*=\\s*([^\\s"'=<>` + '`]+)', 'i');
    const bm: RegExpMatchArray | null = attrs.match(bareRe);
    if (bm !== null && bm.length > 1) {
      return RichContentParser.decodeEntities(bm[1]).trim();
    }
    return '';
  }

  static sanitizeUrl(raw: string, webBase: string = ApiConstants.WEB_BASE): string {
    const trimmed: string = RichContentParser.decodeEntities(raw).trim();
    if (trimmed.length === 0) {
      return '';
    }
    const lower: string = trimmed.toLowerCase();
    if (
      lower.startsWith('javascript:') ||
      lower.startsWith('vbscript:') ||
      lower.startsWith('data:') ||
      lower.startsWith('file:') ||
      lower.startsWith('blob:') ||
      lower.startsWith('about:')
    ) {
      return '';
    }
    if (lower.startsWith('https://')) {
      return trimmed;
    }
    if (lower.startsWith('http://')) {
      return `https://${trimmed.substring(7)}`;
    }
    if (trimmed.startsWith('//')) {
      return `https:${trimmed}`;
    }
    if (trimmed.startsWith('/')) {
      return `${webBase}${trimmed}`;
    }
    if (trimmed.startsWith('#') || trimmed.startsWith('?')) {
      return '';
    }
    return '';
  }

  static isSmileImage(url: string, attrs: string): boolean {
    const cls: string = RichContentParser.getAttr(attrs, 'class').toLowerCase();
    if (cls.includes('smile')) {
      return true;
    }
    const lowerUrl: string = url.toLowerCase();
    return lowerUrl.includes('/img/smiles/');
  }

  static toPhotoPreviewUrl(url: string): string {
    if (url.length === 0) {
      return '';
    }
    const isLain: boolean = url.includes('lain.bgm.tv') || url.includes('lain.bangumi.tv');
    if (!isLain) {
      return url;
    }
    if (url.includes('/pic/photo/l/') && !/\/r\/\d+(?:x\d+)?\/pic\/photo\//i.test(url)) {
      return url.replace(/\/pic\/photo\/l\//i, '/r/800/pic/photo/l/');
    }
    if (url.includes('/pic/cover/l/') && !/\/r\/\d+(?:x\d+)?\/pic\/cover\//i.test(url)) {
      return url.replace(/\/pic\/cover\/l\//i, '/pic/cover/c/');
    }
    return url;
  }

  static toPhotoOriginalUrl(url: string): string {
    if (url.length === 0) {
      return '';
    }
    const isLain: boolean = url.includes('lain.bgm.tv') || url.includes('lain.bangumi.tv');
    if (!isLain) {
      return url;
    }
    return url
      .replace(/\/r\/\d+(?:x\d+)?\/pic\/photo\//i, '/pic/photo/')
      .replace(/\/r\/\d+(?:x\d+)?\/pic\/cover\/(?:g|s|m|c|l)\//i, '/pic/cover/l/')
      .replace(/\/pic\/cover\/(?:g|s|m|c)\//i, '/pic/cover/l/');
  }

  static sanitizeColor(raw: string): string {
    const cleaned: string = raw.trim().toLowerCase().replace(/!important/g, '').trim();
    if (cleaned.length === 0) {
      return '';
    }
    if (/^#[0-9a-f]{6}$/.test(cleaned)) {
      return cleaned.toUpperCase();
    }
    if (/^#[0-9a-f]{3}$/.test(cleaned)) {
      const r: string = cleaned.charAt(1);
      const g: string = cleaned.charAt(2);
      const b: string = cleaned.charAt(3);
      return `#${r}${r}${g}${g}${b}${b}`.toUpperCase();
    }
    const rgbMatch: RegExpMatchArray | null = cleaned.match(/^rgb\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*\)$/);
    if (rgbMatch !== null && rgbMatch.length > 3) {
      const r: number = Math.min(255, Math.max(0, Number.parseInt(rgbMatch[1], 10)));
      const g: number = Math.min(255, Math.max(0, Number.parseInt(rgbMatch[2], 10)));
      const b: number = Math.min(255, Math.max(0, Number.parseInt(rgbMatch[3], 10)));
      if (!Number.isNaN(r) && !Number.isNaN(g) && !Number.isNaN(b)) {
        const rh: string = r.toString(16).padStart(2, '0');
        const gh: string = g.toString(16).padStart(2, '0');
        const bh: string = b.toString(16).padStart(2, '0');
        return `#${rh}${gh}${bh}`.toUpperCase();
      }
    }
    const named: string | undefined = NAMED_COLORS[cleaned];
    return named !== undefined ? named : '';
  }

  /**
   * Adjust inline custom text color only when unreadable against the active surface theme.
   */
  static adaptColorForTheme(hexColor: string, isDark: boolean): string {
    if (!/^#[0-9A-F]{6}$/.test(hexColor)) {
      return '';
    }
    const r: number = Number.parseInt(hexColor.substring(1, 3), 16);
    const g: number = Number.parseInt(hexColor.substring(3, 5), 16);
    const b: number = Number.parseInt(hexColor.substring(5, 7), 16);
    const lum: number = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
    if (isDark && lum < 0.25) {
      return '';
    }
    if (!isDark && lum > 0.85) {
      return '';
    }
    return hexColor;
  }

  static classifyLink(rawHref: string, webBase: string = ApiConstants.WEB_BASE): RichLinkTarget {
    const url: string = RichContentParser.sanitizeUrl(rawHref, webBase);
    if (url.length === 0) {
      return { kind: 'none', id: 0, slug: '', topicType: '', url: '' };
    }
    const lower: string = url.toLowerCase();
    const isBgmHost: boolean =
      lower.startsWith('https://bgm.tv/') ||
      lower.startsWith('https://bangumi.tv/') ||
      lower.startsWith('https://chii.in/') ||
      lower === 'https://bgm.tv' ||
      lower === 'https://bangumi.tv' ||
      lower === 'https://chii.in';
    if (!isBgmHost) {
      return { kind: 'external', id: 0, slug: '', topicType: '', url: url };
    }

    const rakuenTopicMatch: RegExpMatchArray | null = url.match(/\/rakuen\/topic\/(group|subject)\/(\d+)(?:[/?#]|$)/i);
    if (rakuenTopicMatch !== null && rakuenTopicMatch.length > 2) {
      const id: number = Number.parseInt(rakuenTopicMatch[2], 10);
      if (!Number.isNaN(id) && id > 0) {
        return { kind: 'topic', id: id, slug: '', topicType: rakuenTopicMatch[1].toLowerCase(), url: url };
      }
    }
    const topicMatch: RegExpMatchArray | null = url.match(/\/(group|subject)\/topic\/(\d+)(?:[/?#]|$)/i);
    if (topicMatch !== null && topicMatch.length > 2) {
      const id: number = Number.parseInt(topicMatch[2], 10);
      if (!Number.isNaN(id) && id > 0) {
        return { kind: 'topic', id: id, slug: '', topicType: topicMatch[1].toLowerCase(), url: url };
      }
    }
    const blogMatch: RegExpMatchArray | null = url.match(/\/blog\/(\d+)(?:[/?#]|$)/i);
    if (blogMatch !== null && blogMatch.length > 1) {
      const id: number = Number.parseInt(blogMatch[1], 10);
      if (!Number.isNaN(id) && id > 0) {
        return { kind: 'blog', id: id, slug: '', topicType: '', url: url };
      }
    }
    const charMatch: RegExpMatchArray | null = url.match(/\/character\/(\d+)(?:[/?#]|$)/i);
    if (charMatch !== null && charMatch.length > 1) {
      const id: number = Number.parseInt(charMatch[1], 10);
      if (!Number.isNaN(id) && id > 0) {
        return { kind: 'character', id: id, slug: '', topicType: '', url: url };
      }
    }
    const personMatch: RegExpMatchArray | null = url.match(/\/person\/(\d+)(?:[/?#]|$)/i);
    if (personMatch !== null && personMatch.length > 1) {
      const id: number = Number.parseInt(personMatch[1], 10);
      if (!Number.isNaN(id) && id > 0) {
        return { kind: 'person', id: id, slug: '', topicType: '', url: url };
      }
    }
    const catalogMatch: RegExpMatchArray | null = url.match(/\/index\/(\d+)(?:[/?#]|$)/i);
    if (catalogMatch !== null && catalogMatch.length > 1) {
      const id: number = Number.parseInt(catalogMatch[1], 10);
      if (!Number.isNaN(id) && id > 0) {
        return { kind: 'catalog', id: id, slug: '', topicType: '', url: url };
      }
    }
    const subjectMatch: RegExpMatchArray | null = url.match(/\/subject\/(\d+)(?:[/?#]|$)/i);
    if (subjectMatch !== null && subjectMatch.length > 1) {
      const id: number = Number.parseInt(subjectMatch[1], 10);
      if (!Number.isNaN(id) && id > 0) {
        return { kind: 'subject', id: id, slug: '', topicType: '', url: url };
      }
    }
    const groupMatch: RegExpMatchArray | null = url.match(/\/group\/([^/?#]+)(?:[/?#]|$)/i);
    if (groupMatch !== null && groupMatch.length > 1) {
      const slug: string = RichContentParser.decodeEntities(groupMatch[1]).trim();
      if (slug.length > 0 && !SKIPPED_GROUP_SLUGS.has(slug.toLowerCase())) {
        return { kind: 'group', id: 0, slug: slug, topicType: '', url: url };
      }
    }
    return { kind: 'external', id: 0, slug: '', topicType: '', url: url };
  }

  /**
   * Parse inline `div.likes_grid` HTML into read-only ReactionItem[].
   */
  static parseReactionsGrid(chunkHtml: string, webBase: string = ApiConstants.WEB_BASE): ReactionItem[] {
    const reactions: ReactionItem[] = [];
    const gridInner: string = RichContentParser.extractBalancedTagInner(
      chunkHtml,
      /<div[^>]*class="[^"]*\blikes_grid\b[^"]*"[^>]*>/i,
      'div'
    );
    if (gridInner.trim().length === 0) {
      return reactions;
    }
    const anchorRegex: RegExp = /<a\b([^>]*)>([\s\S]*?)<\/a>/gi;
    let m: RegExpExecArray | null = anchorRegex.exec(gridInner);
    while (m !== null && reactions.length < 24) {
      const attrs: string = m[1];
      const inner: string = m[2];
      const cls: string = RichContentParser.getAttr(attrs, 'class').toLowerCase();
      const val: string = RichContentParser.getAttr(attrs, 'data-like-value');
      if (val.length === 0 && !cls.includes('item')) {
        m = anchorRegex.exec(gridInner);
        continue;
      }

      let count: number = 0;
      const numMatch: RegExpMatchArray | null = inner.match(/<span[^>]*class="[^"]*\bnum\b[^"]*"[^>]*>\s*(\d+)\s*<\/span>/i);
      if (numMatch !== null && numMatch.length > 1) {
        const parsedCount: number = Number.parseInt(numMatch[1], 10);
        count = Number.isNaN(parsedCount) ? 0 : parsedCount;
      } else {
        const fallbackNum: RegExpMatchArray | null = inner.match(/\b(\d+)\b/);
        if (fallbackNum !== null && fallbackNum.length > 1) {
          const parsedCount: number = Number.parseInt(fallbackNum[1], 10);
          count = Number.isNaN(parsedCount) ? 0 : parsedCount;
        }
      }

      let emojiUrl: string = '';
      const imgMatch: RegExpMatchArray | null = inner.match(/<img[^>]+src=["']([^"']+)["']/i);
      if (imgMatch !== null && imgMatch.length > 1) {
        emojiUrl = RichContentParser.sanitizeUrl(imgMatch[1], webBase);
      } else {
        const bgMatch: RegExpMatchArray | null = inner.match(/background-image\s*:\s*url\((?:&quot;|['"])?([^'")]+?)(?:&quot;|['"])?\)/i);
        if (bgMatch !== null && bgMatch.length > 1) {
          emojiUrl = RichContentParser.sanitizeUrl(bgMatch[1], webBase);
        }
      }

      const rawTitle: string = RichContentParser.getAttr(attrs, 'title') ||
        RichContentParser.getAttr(attrs, 'data-title') ||
        RichContentParser.getAttr(attrs, 'aria-label');
      const altMatch: RegExpMatchArray | null = inner.match(/alt=["']([^"']+)["']/i);
      const label: string = rawTitle.length > 0
        ? rawTitle
        : (altMatch !== null && altMatch.length > 1 ? RichContentParser.decodeEntities(altMatch[1]).trim() : '');

      if (count > 0 || emojiUrl.length > 0 || val.length > 0) {
        const item: ReactionItem = new ReactionItem();
        item.value = val;
        item.emojiUrl = emojiUrl;
        item.label = label;
        item.count = count;
        item.selected = cls.includes('selected');
        reactions.push(item);
      }
      m = anchorRegex.exec(gridInner);
    }
    return reactions;
  }

  static resolveSmileIdUrl(rawId: string | number, webBase: string = ApiConstants.WEB_BASE): string {
    const num: number = typeof rawId === 'number' ? rawId : Number.parseInt(rawId.trim(), 10);
    if (Number.isNaN(num) || num <= 0) {
      return '';
    }
    if (num <= 23) {
      const ext: string = (num === 11 || num === 23) ? 'gif' : 'png';
      return `${webBase}/img/smiles/bgm/${`${num}`.padStart(2, '0')}.${ext}`;
    }
    if (num < 200) {
      const tvIdx: number = num - 23;
      return `${webBase}/img/smiles/tv/${`${tvIdx}`.padStart(2, '0')}.gif`;
    }
    if (num < 500) {
      return `${webBase}/img/smiles/tv_vs/bgm_${num}.png`;
    }
    return `${webBase}/img/smiles/tv_500/bgm_${num}.gif`;
  }

  /**
   * Parse `var data_likes_list = { "<postId>": { "<val>": { emoji, total, selected } } };` from full page HTML.
   */
  static parseDataLikesListScript(fullHtml: string, webBase: string = ApiConstants.WEB_BASE): Map<string, ReactionItem[]> {
    const map: Map<string, ReactionItem[]> = new Map<string, ReactionItem[]>();
    const markerMatch: RegExpExecArray | null = /(?:var\s+)?data_likes_list\s*=\s*\{/.exec(fullHtml);
    if (markerMatch === null || markerMatch.index === undefined) {
      return map;
    }
    const braceStart: number = fullHtml.indexOf('{', markerMatch.index);
    if (braceStart < 0) {
      return map;
    }
    const jsonText: string = RichContentParser.extractBalancedJsonObject(fullHtml, braceStart);
    if (jsonText.length === 0) {
      return map;
    }
    try {
      const root: Record<string, Record<string, ParsedLikeJsonEntry>> =
        JSON.parse(jsonText) as Record<string, Record<string, ParsedLikeJsonEntry>>;
      const postIds: string[] = Object.keys(root);
      for (let i: number = 0; i < postIds.length; i++) {
        const postId: string = postIds[i];
        const entriesObj: Record<string, ParsedLikeJsonEntry> | undefined = root[postId];
        if (entriesObj === undefined || entriesObj === null) {
          continue;
        }
        const keys: string[] = Object.keys(entriesObj);
        const list: ReactionItem[] = [];
        for (let j: number = 0; j < keys.length && list.length < 24; j++) {
          const valKey: string = keys[j];
          const entry: ParsedLikeJsonEntry | undefined = entriesObj[valKey];
          if (entry === undefined || entry === null) {
            continue;
          }
          const total: number = typeof entry.total === 'number' && !Number.isNaN(entry.total) ? entry.total : 0;
          if (total <= 0) {
            continue;
          }
          const item: ReactionItem = new ReactionItem();
          item.value = valKey;
          item.count = total;
          item.selected = entry.selected === true;
          item.label = typeof entry.title === 'string' ? entry.title : '';
          if (typeof entry.emoji === 'number') {
            const mapped: string = RichContentParser.resolveSmileIdUrl(entry.emoji, webBase);
            if (mapped.length > 0) {
              item.emojiUrl = mapped;
            }
            if (item.label.length === 0) {
              item.label = `(bgm${entry.emoji})`;
            }
          } else if (typeof entry.emoji === 'string') {
            const rawEmoji: string = entry.emoji.trim();
            if (rawEmoji.startsWith('http://') || rawEmoji.startsWith('https://') || rawEmoji.startsWith('//') || rawEmoji.startsWith('/')) {
              item.emojiUrl = RichContentParser.sanitizeUrl(rawEmoji, webBase);
            } else if (/^\d+$/.test(rawEmoji)) {
              const mapped: string = RichContentParser.resolveSmileIdUrl(rawEmoji, webBase);
              if (mapped.length > 0) {
                item.emojiUrl = mapped;
              }
              if (item.label.length === 0) {
                item.label = `(bgm${rawEmoji})`;
              }
            } else if (rawEmoji.length > 0 && item.label.length === 0) {
              item.label = rawEmoji;
            }
          }
          list.push(item);
        }
        if (list.length > 0) {
          map.set(postId, list);
        }
      }
    } catch (e) {
      return map;
    }
    return map;
  }

  /**
   * Merge inline grid reactions (which carry exact CSS emoji URLs) with script `data_likes_list` entries.
   */
  static mergeReactions(gridList: ReactionItem[], scriptList: ReactionItem[] | undefined): ReactionItem[] {
    if (gridList.length === 0) {
      return scriptList !== undefined ? scriptList.slice() : [];
    }
    if (scriptList === undefined || scriptList.length === 0) {
      return gridList;
    }
    const byVal: Map<string, ReactionItem> = new Map<string, ReactionItem>();
    for (let i: number = 0; i < gridList.length; i++) {
      if (gridList[i].value.length > 0) {
        byVal.set(gridList[i].value, gridList[i]);
      }
    }
    const merged: ReactionItem[] = gridList.slice();
    for (let i: number = 0; i < scriptList.length; i++) {
      const sr: ReactionItem = scriptList[i];
      const existing: ReactionItem | undefined = byVal.get(sr.value);
      if (existing !== undefined) {
        if (existing.count === 0 && sr.count > 0) {
          existing.count = sr.count;
        }
        if (sr.selected) {
          existing.selected = true;
        }
        if (existing.emojiUrl.length === 0 && sr.emojiUrl.length > 0) {
          existing.emojiUrl = sr.emojiUrl;
        }
        if (existing.label.length === 0 && sr.label.length > 0) {
          existing.label = sr.label;
        }
      } else {
        merged.push(sr);
      }
    }
    return merged;
  }

  private static extractBalancedJsonObject(text: string, startIdx: number): string {
    let depth: number = 0;
    let inString: string = '';
    let escaped: boolean = false;
    for (let i: number = startIdx; i < text.length; i++) {
      const ch: string = text.charAt(i);
      if (inString.length > 0) {
        if (escaped) {
          escaped = false;
        } else if (ch === '\\') {
          escaped = true;
        } else if (ch === inString) {
          inString = '';
        }
      } else {
        if (ch === '"' || ch === "'") {
          inString = ch;
        } else if (ch === '{') {
          depth += 1;
        } else if (ch === '}') {
          depth -= 1;
          if (depth === 0) {
            return text.substring(startIdx, i + 1);
          }
        }
      }
    }
    return '';
  }

  /**
   * Quick check whether raw HTML contains visible non-text content (image, smile, hr, quote, code, etc.).
   */
  static hasVisualContent(html: string): boolean {
    if (html.trim().length === 0) {
      return false;
    }
    return /<img\b/i.test(html) || /<hr\b/i.test(html) || /class="[^"]*\b(?:quote|codeHighlight|text_mask)\b/i.test(html);
  }

  /**
   * Strip noisy tags (likes_grid, script, style, HTML comments) before generating plain text or AST.
   */
  static stripNoiseSections(html: string): string {
    let out: string = html
      .replace(/<!--[\s\S]*?-->/g, '')
      .replace(/<script\b[^>]*>[\s\S]*?<\/script>/gi, '')
      .replace(/<style\b[^>]*>[\s\S]*?<\/style>/gi, '');

    let guard: number = 0;
    while (guard < 16) {
      guard += 1;
      const re: RegExp = /<div[^>]*class="[^"]*\blikes_grid\b[^"]*"[^>]*>/i;
      const m: RegExpExecArray | null = re.exec(out);
      if (m === null || m.index === undefined) {
        break;
      }
      const closeIdx: number = RichContentParser.findMatchingCloseIndex(out, m.index + m[0].length, 'div');
      if (closeIdx < 0) {
        break;
      }
      const closeEnd: number = out.indexOf('>', closeIdx);
      out = out.substring(0, m.index) + out.substring(closeEnd >= 0 ? closeEnd + 1 : closeIdx + 6);
    }
    return out;
  }

  /**
   * Convert cleaned HTML fragment into readable plain text while preserving smile alt tags like (bgm38).
   */
  static toPlainText(html: string): string {
    if (html.length === 0) {
      return '';
    }
    const cleaned: string = RichContentParser.stripNoiseSections(html)
      .replace(/<img\b([^>]*)>/gi, (_m: string, attrs: string): string => {
        const src: string = RichContentParser.getAttr(attrs, 'src') || RichContentParser.getAttr(attrs, 'data-src');
        const alt: string = RichContentParser.getAttr(attrs, 'alt');
        if (RichContentParser.isSmileImage(src, attrs)) {
          return alt.length > 0 ? alt : '[表情]';
        }
        return alt.length > 0 ? `[图片: ${alt}]` : '[图片]';
      })
      .replace(/<br\s*\/?>/gi, '\n')
      .replace(/<\/(?:p|div|blockquote|pre|li|h[1-6])>/gi, '\n')
      .replace(/<[^>]+>/g, '');
    return RichContentParser.decodeEntities(cleaned)
      .replace(/\r\n/g, '\n')
      .replace(/\r/g, '\n')
      .replace(/[ \t]+\n/g, '\n')
      .replace(/\n{3,}/g, '\n\n')
      .trim();
  }

  /**
   * Parse an HTML fragment into a structured RichContentDoc (cached in bounded LRU memory).
   */
  static parse(rawHtml: string, webBase: string = ApiConstants.WEB_BASE): RichContentDoc {
    if (rawHtml.length === 0) {
      return new RichContentDoc();
    }
    const key: string = `${webBase}|${rawHtml.length}|${ResponseCacheStore.hashHex8(rawHtml)}`;
    const hit: RichContentDoc | undefined = parseCache.get(key);
    if (hit !== undefined) {
      parseCache.delete(key);
      parseCache.set(key, hit);
      return hit;
    }

    const doc: RichContentDoc = new RichContentDoc();
    const cleaned: string = RichContentParser.stripNoiseSections(rawHtml);
    const maskCounter: number[] = [0];
    doc.blocks = RichContentParser.parseBlocksInternal(cleaned, webBase, doc.galleryImages, maskCounter, 0);
    doc.hasNonText = RichContentParser.computeHasNonText(doc.blocks, doc.galleryImages);

    if (parseCache.size >= MAX_PARSE_CACHE_ENTRIES) {
      const oldest: IteratorResult<string> = parseCache.keys().next();
      if (!oldest.done && oldest.value !== undefined) {
        parseCache.delete(oldest.value);
      }
    }
    parseCache.set(key, doc);
    return doc;
  }

  private static computeHasNonText(blocks: RichBlock[], gallery: RichGalleryImage[]): boolean {
    if (gallery.length > 0) {
      return true;
    }
    for (let i: number = 0; i < blocks.length; i++) {
      const b: RichBlock = blocks[i];
      if (b.kind !== 'paragraph') {
        return true;
      }
      for (let j: number = 0; j < b.inlines.length; j++) {
        const n: RichInlineNode = b.inlines[j];
        if (n.kind === 'emoji' || n.kind === 'link' || n.masked || n.isCode || n.bold || n.italic ||
          n.underline || n.strikethrough || n.color.length > 0 || n.fontSize > 0) {
          return true;
        }
      }
    }
    return false;
  }

  private static defaultStyle(): InlineStyleState {
    return {
      bold: false,
      italic: false,
      underline: false,
      strikethrough: false,
      color: '',
      fontSize: 0,
      href: '',
      maskId: -1,
      isCode: false
    };
  }

  private static cloneStyle(src: InlineStyleState): InlineStyleState {
    return {
      bold: src.bold,
      italic: src.italic,
      underline: src.underline,
      strikethrough: src.strikethrough,
      color: src.color,
      fontSize: src.fontSize,
      href: src.href,
      maskId: src.maskId,
      isCode: src.isCode
    };
  }

  private static applyInlineCss(styleStr: string, target: InlineStyleState, ignoreMaskColors: boolean): void {
    if (styleStr.length === 0) {
      return;
    }
    const decls: string[] = styleStr.split(';');
    for (let i: number = 0; i < decls.length; i++) {
      const colonIdx: number = decls[i].indexOf(':');
      if (colonIdx <= 0) {
        continue;
      }
      const prop: string = decls[i].substring(0, colonIdx).trim().toLowerCase();
      const val: string = decls[i].substring(colonIdx + 1).trim().toLowerCase();
      if (prop === 'font-weight') {
        if (val === 'bold' || val === 'bolder' || val === '700' || val === '800' || val === '900') {
          target.bold = true;
        }
      } else if (prop === 'font-style') {
        if (val === 'italic' || val === 'oblique') {
          target.italic = true;
        }
      } else if (prop === 'text-decoration' || prop === 'text-decoration-line') {
        if (val.includes('underline')) {
          target.underline = true;
        }
        if (val.includes('line-through')) {
          target.strikethrough = true;
        }
      } else if (prop === 'color' && !ignoreMaskColors) {
        const sanitized: string = RichContentParser.sanitizeColor(val);
        if (sanitized.length > 0) {
          target.color = sanitized;
        }
      } else if (prop === 'font-size') {
        const pxMatch: RegExpMatchArray | null = val.match(/^(\d+(?:\.\d+)?)\s*px$/);
        if (pxMatch !== null && pxMatch.length > 1) {
          const px: number = Number.parseFloat(pxMatch[1]);
          if (!Number.isNaN(px) && px >= 8) {
            target.fontSize = Math.max(10, Math.min(28, Math.round(px)));
          }
        }
      }
    }
  }

  private static extractAlign(attrs: string): string {
    const styleStr: string = RichContentParser.getAttr(attrs, 'style').toLowerCase();
    const styleAlign: RegExpMatchArray | null = styleStr.match(/text-align\s*:\s*(left|center|right|start|end)/);
    if (styleAlign !== null && styleAlign.length > 1) {
      const v: string = styleAlign[1];
      if (v === 'center') {
        return 'center';
      }
      if (v === 'right' || v === 'end') {
        return 'end';
      }
      return 'start';
    }
    const attrAlign: string = RichContentParser.getAttr(attrs, 'align').toLowerCase();
    if (attrAlign === 'center') {
      return 'center';
    }
    if (attrAlign === 'right' || attrAlign === 'end') {
      return 'end';
    }
    return '';
  }

  private static parseBlocksInternal(
    html: string,
    webBase: string,
    gallery: RichGalleryImage[],
    maskCounter: number[],
    quoteDepth: number
  ): RichBlock[] {
    const blocks: RichBlock[] = [];
    let currentInlines: RichInlineNode[] = [];
    let currentAlign: string = 'start';
    const alignStack: string[] = ['start'];
    let style: InlineStyleState = RichContentParser.defaultStyle();
    const styleStack: StyleFrame[] = [];

    const flushParagraph = (): void => {
      const trimmed: RichInlineNode[] = RichContentParser.trimParagraphInlines(currentInlines);
      if (trimmed.length > 0) {
        const p: RichBlock = new RichBlock();
        p.kind = 'paragraph';
        p.align = currentAlign;
        p.inlines = trimmed;
        blocks.push(p);
      }
      currentInlines = [];
    };

    const pushText = (rawText: string): void => {
      const normalized: string = RichContentParser.decodeEntities(rawText)
        .replace(/\r\n/g, '\n')
        .replace(/\r/g, '\n')
        .replace(/[ \t\n]+/g, ' ');
      if (normalized.length === 0) {
        return;
      }
      const kind: string = style.href.length > 0 ? 'link' : 'text';
      const node: RichInlineNode = new RichInlineNode();
      node.kind = kind;
      node.text = normalized;
      node.href = style.href;
      node.bold = style.bold;
      node.italic = style.italic;
      node.underline = style.underline;
      node.strikethrough = style.strikethrough;
      node.color = style.color;
      node.fontSize = style.fontSize;
      node.masked = style.maskId >= 0;
      node.maskId = style.maskId;
      node.isCode = style.isCode;
      RichContentParser.appendMergedInline(currentInlines, node);
    };

    const len: number = html.length;
    let i: number = 0;

    while (i < len) {
      const lt: number = html.indexOf('<', i);
      if (lt < 0) {
        pushText(html.substring(i));
        break;
      }
      if (lt > i) {
        pushText(html.substring(i, lt));
      }
      const gt: number = RichContentParser.findTagCloseAngle(html, lt + 1);
      if (gt < 0) {
        pushText(html.substring(lt));
        break;
      }

      const rawTag: string = html.substring(lt + 1, gt).trim();
      i = gt + 1;
      if (rawTag.length === 0 || rawTag.startsWith('!')) {
        continue;
      }

      const isClose: boolean = rawTag.startsWith('/');
      const isSelfClosing: boolean = !isClose && rawTag.endsWith('/');
      const cleanTagBody: string = isClose
        ? rawTag.substring(1).trim()
        : (isSelfClosing ? rawTag.substring(0, rawTag.length - 1).trim() : rawTag);
      const wsMatch: RegExpMatchArray | null = cleanTagBody.match(/^([a-zA-Z0-9]+)/);
      if (wsMatch === null || wsMatch.length < 2) {
        continue;
      }
      const tagName: string = wsMatch[1].toLowerCase();
      const attrs: string = cleanTagBody.substring(tagName.length);

      if (isClose) {
        if (tagName === 'p' || tagName === 'div' || tagName === 'h1' || tagName === 'h2' ||
          tagName === 'h3' || tagName === 'h4' || tagName === 'h5' || tagName === 'h6') {
          flushParagraph();
          if (alignStack.length > 1) {
            alignStack.pop();
          }
          currentAlign = alignStack[alignStack.length - 1];
        }
        // Pop matching inline style frame
        for (let s: number = styleStack.length - 1; s >= 0; s--) {
          if (styleStack[s].tag === tagName) {
            style = styleStack[s].prev;
            styleStack.splice(s, styleStack.length - s);
            break;
          }
        }
        continue;
      }

      // Opening or self-closing tag
      if (tagName === 'br') {
        const brNode: RichInlineNode = new RichInlineNode();
        brNode.kind = 'br';
        brNode.text = '\n';
        currentInlines.push(brNode);
        continue;
      }

      if (tagName === 'hr') {
        flushParagraph();
        const hrBlock: RichBlock = new RichBlock();
        hrBlock.kind = 'hr';
        blocks.push(hrBlock);
        continue;
      }

      if (tagName === 'img') {
        const rawSrc: string =
          RichContentParser.getAttr(attrs, 'src') ||
          RichContentParser.getAttr(attrs, 'data-src') ||
          RichContentParser.getAttr(attrs, 'data-original');
        const safeSrc: string = RichContentParser.sanitizeUrl(rawSrc, webBase);
        if (safeSrc.length === 0) {
          continue;
        }
        const altText: string = RichContentParser.getAttr(attrs, 'alt') || RichContentParser.getAttr(attrs, 'title');
        if (RichContentParser.isSmileImage(safeSrc, attrs)) {
          const smileNode: RichInlineNode = new RichInlineNode();
          smileNode.kind = 'emoji';
          smileNode.imgUrl = safeSrc;
          smileNode.alt = altText.length > 0 ? altText : '[表情]';
          smileNode.href = style.href;
          smileNode.masked = style.maskId >= 0;
          smileNode.maskId = style.maskId;
          currentInlines.push(smileNode);
        } else {
          // Content image: emit as a dedicated responsive block and assign gallery index
          flushParagraph();
          const previewUrl: string = RichContentParser.toPhotoPreviewUrl(safeSrc);
          const originalUrl: string = RichContentParser.toPhotoOriginalUrl(safeSrc);
          const idx: number = gallery.length;
          gallery.push({
            previewUrl: previewUrl,
            originalUrl: originalUrl,
            title: altText
          });
          const imgBlock: RichBlock = new RichBlock();
          imgBlock.kind = 'image';
          imgBlock.imgUrl = previewUrl;
          imgBlock.originalImgUrl = originalUrl;
          imgBlock.imgAlt = altText;
          imgBlock.imgHref = style.href;
          imgBlock.imgIndex = idx;
          blocks.push(imgBlock);
        }
        continue;
      }

      if (tagName === 'pre') {
        flushParagraph();
        const closePre: number = RichContentParser.findMatchingCloseIndex(html, i, 'pre');
        const preInner: string = closePre >= 0 ? html.substring(i, closePre) : html.substring(i);
        if (closePre >= 0) {
          const closeEnd: number = html.indexOf('>', closePre);
          i = closeEnd >= 0 ? closeEnd + 1 : len;
        } else {
          i = len;
        }
        const codeText: string = RichContentParser.extractCodeText(preInner);
        if (codeText.length > 0) {
          const cb: RichBlock = new RichBlock();
          cb.kind = 'code';
          cb.codeText = codeText;
          blocks.push(cb);
        }
        continue;
      }

      if (tagName === 'blockquote') {
        flushParagraph();
        const closeBq: number = RichContentParser.findMatchingCloseIndex(html, i, 'blockquote');
        const bqInner: string = closeBq >= 0 ? html.substring(i, closeBq) : html.substring(i);
        if (closeBq >= 0) {
          const closeEnd: number = html.indexOf('>', closeBq);
          i = closeEnd >= 0 ? closeEnd + 1 : len;
        } else {
          i = len;
        }
        const childBlocks: RichBlock[] = RichContentParser.parseBlocksInternal(
          bqInner,
          webBase,
          gallery,
          maskCounter,
          quoteDepth + 1
        );
        if (childBlocks.length > 0) {
          if (quoteDepth < MAX_QUOTE_DEPTH) {
            const qb: RichBlock = new RichBlock();
            qb.kind = 'quote';
            qb.children = childBlocks;
            blocks.push(qb);
          } else {
            for (let c: number = 0; c < childBlocks.length; c++) {
              blocks.push(childBlocks[c]);
            }
          }
        }
        continue;
      }

      if (tagName === 'ul' || tagName === 'ol') {
        flushParagraph();
        const closeList: number = RichContentParser.findMatchingCloseIndex(html, i, tagName);
        const listInner: string = closeList >= 0 ? html.substring(i, closeList) : html.substring(i);
        if (closeList >= 0) {
          const closeEnd: number = html.indexOf('>', closeList);
          i = closeEnd >= 0 ? closeEnd + 1 : len;
        } else {
          i = len;
        }
        const listItems: RichBlock[][] = RichContentParser.parseListItems(listInner, webBase, gallery, maskCounter, quoteDepth);
        if (listItems.length > 0) {
          const lb: RichBlock = new RichBlock();
          lb.kind = 'list';
          lb.ordered = tagName === 'ol';
          lb.listItems = listItems;
          blocks.push(lb);
        }
        continue;
      }

      if (tagName === 'div') {
        const cls: string = RichContentParser.getAttr(attrs, 'class').toLowerCase();
        if (cls.includes('codehighlight')) {
          flushParagraph();
          const closeDiv: number = RichContentParser.findMatchingCloseIndex(html, i, 'div');
          const divInner: string = closeDiv >= 0 ? html.substring(i, closeDiv) : html.substring(i);
          if (closeDiv >= 0) {
            const closeEnd: number = html.indexOf('>', closeDiv);
            i = closeEnd >= 0 ? closeEnd + 1 : len;
          } else {
            i = len;
          }
          const codeText: string = RichContentParser.extractCodeText(divInner);
          if (codeText.length > 0) {
            const cb: RichBlock = new RichBlock();
            cb.kind = 'code';
            cb.codeText = codeText;
            blocks.push(cb);
          }
          continue;
        }
        if (cls.includes('quote')) {
          flushParagraph();
          const closeDiv: number = RichContentParser.findMatchingCloseIndex(html, i, 'div');
          const divInner: string = closeDiv >= 0 ? html.substring(i, closeDiv) : html.substring(i);
          if (closeDiv >= 0) {
            const closeEnd: number = html.indexOf('>', closeDiv);
            i = closeEnd >= 0 ? closeEnd + 1 : len;
          } else {
            i = len;
          }
          const qInner: string = RichContentParser.stripOuterQTag(divInner);
          const childBlocks: RichBlock[] = RichContentParser.parseBlocksInternal(
            qInner,
            webBase,
            gallery,
            maskCounter,
            quoteDepth + 1
          );
          if (childBlocks.length > 0) {
            if (quoteDepth < MAX_QUOTE_DEPTH) {
              const qb: RichBlock = new RichBlock();
              qb.kind = 'quote';
              qb.children = childBlocks;
              blocks.push(qb);
            } else {
              for (let c: number = 0; c < childBlocks.length; c++) {
                blocks.push(childBlocks[c]);
              }
            }
          }
          continue;
        }
        flushParagraph();
        const nextAlign: string = RichContentParser.extractAlign(attrs);
        alignStack.push(nextAlign.length > 0 ? nextAlign : currentAlign);
        currentAlign = alignStack[alignStack.length - 1];
        continue;
      }

      if (tagName === 'p' || tagName === 'h1' || tagName === 'h2' || tagName === 'h3' ||
        tagName === 'h4' || tagName === 'h5' || tagName === 'h6') {
        flushParagraph();
        const nextAlign: string = RichContentParser.extractAlign(attrs);
        alignStack.push(nextAlign.length > 0 ? nextAlign : currentAlign);
        currentAlign = alignStack[alignStack.length - 1];
        if (tagName.startsWith('h')) {
          styleStack.push({ tag: tagName, prev: style });
          style = RichContentParser.cloneStyle(style);
          style.bold = true;
          if (tagName === 'h1') {
            style.fontSize = 20;
          } else if (tagName === 'h2') {
            style.fontSize = 18;
          } else if (tagName === 'h3') {
            style.fontSize = 16;
          }
        }
        continue;
      }

      if (VOID_TAGS.has(tagName) || isSelfClosing) {
        continue;
      }

      // Inline formatting tags
      const clsAttr: string = RichContentParser.getAttr(attrs, 'class').toLowerCase();
      const styleAttr: string = RichContentParser.getAttr(attrs, 'style');
      const isMaskSpan: boolean = tagName === 'span' && clsAttr.includes('text_mask');
      if (
        tagName === 'b' || tagName === 'strong' ||
        tagName === 'i' || tagName === 'em' ||
        tagName === 'u' ||
        tagName === 's' || tagName === 'del' || tagName === 'strike' ||
        tagName === 'code' ||
        tagName === 'a' ||
        tagName === 'span' ||
        tagName === 'font'
      ) {
        styleStack.push({ tag: tagName, prev: style });
        style = RichContentParser.cloneStyle(style);
        if (tagName === 'b' || tagName === 'strong') {
          style.bold = true;
        } else if (tagName === 'i' || tagName === 'em') {
          style.italic = true;
        } else if (tagName === 'u') {
          style.underline = true;
        } else if (tagName === 's' || tagName === 'del' || tagName === 'strike') {
          style.strikethrough = true;
        } else if (tagName === 'code') {
          style.isCode = true;
        } else if (tagName === 'a') {
          const safeHref: string = RichContentParser.sanitizeUrl(RichContentParser.getAttr(attrs, 'href'), webBase);
          if (safeHref.length > 0) {
            style.href = safeHref;
          }
        } else if (tagName === 'font') {
          const c: string = RichContentParser.sanitizeColor(RichContentParser.getAttr(attrs, 'color'));
          if (c.length > 0) {
            style.color = c;
          }
        }
        if (isMaskSpan) {
          maskCounter[0] = maskCounter[0] + 1;
          style.maskId = maskCounter[0];
        }
        RichContentParser.applyInlineCss(styleAttr, style, isMaskSpan || style.maskId >= 0);
      }
    }

    flushParagraph();
    return blocks;
  }

  private static parseListItems(
    listInner: string,
    webBase: string,
    gallery: RichGalleryImage[],
    maskCounter: number[],
    quoteDepth: number
  ): RichBlock[][] {
    const items: RichBlock[][] = [];
    const liOpenRegex: RegExp = /<li\b[^>]*>/gi;
    let searchFrom: number = 0;
    while (searchFrom < listInner.length && items.length < 80) {
      liOpenRegex.lastIndex = searchFrom;
      const m: RegExpExecArray | null = liOpenRegex.exec(listInner);
      if (m === null || m.index === undefined) {
        break;
      }
      const startContent: number = m.index + m[0].length;
      const closeIdx: number = RichContentParser.findMatchingCloseIndex(listInner, startContent, 'li');
      let itemHtml: string = '';
      if (closeIdx >= 0) {
        itemHtml = listInner.substring(startContent, closeIdx);
        const closeEnd: number = listInner.indexOf('>', closeIdx);
        searchFrom = closeEnd >= 0 ? closeEnd + 1 : listInner.length;
      } else {
        itemHtml = listInner.substring(startContent);
        searchFrom = listInner.length;
      }
      const childBlocks: RichBlock[] = RichContentParser.parseBlocksInternal(
        itemHtml,
        webBase,
        gallery,
        maskCounter,
        quoteDepth
      );
      if (childBlocks.length > 0) {
        items.push(childBlocks);
      }
    }
    return items;
  }

  private static stripOuterQTag(html: string): string {
    const trimmed: string = html.trim();
    const m: RegExpMatchArray | null = trimmed.match(/^<q\b[^>]*>([\s\S]*)<\/q>$/i);
    if (m !== null && m.length > 1) {
      return m[1];
    }
    return html;
  }

  private static extractCodeText(html: string): string {
    const withNewlines: string = html
      .replace(/<br\s*\/?>/gi, '\n')
      .replace(/<[^>]+>/g, '');
    return RichContentParser.decodeEntities(withNewlines)
      .replace(/\r\n/g, '\n')
      .replace(/\r/g, '\n')
      .replace(/^\n+/, '')
      .replace(/\n+$/, '');
  }

  private static appendMergedInline(list: RichInlineNode[], next: RichInlineNode): void {
    if (list.length > 0 && (next.kind === 'text' || next.kind === 'link')) {
      const prev: RichInlineNode = list[list.length - 1];
      if (
        prev.kind === next.kind &&
        prev.href === next.href &&
        prev.bold === next.bold &&
        prev.italic === next.italic &&
        prev.underline === next.underline &&
        prev.strikethrough === next.strikethrough &&
        prev.color === next.color &&
        prev.fontSize === next.fontSize &&
        prev.masked === next.masked &&
        prev.maskId === next.maskId &&
        prev.isCode === next.isCode
      ) {
        prev.text = prev.text + next.text;
        return;
      }
    }
    list.push(next);
  }

  private static trimParagraphInlines(raw: RichInlineNode[]): RichInlineNode[] {
    let start: number = 0;
    let end: number = raw.length;
    while (start < end) {
      const n: RichInlineNode = raw[start];
      if (n.kind === 'br' || (n.kind === 'text' && n.text.trim().length === 0)) {
        start += 1;
      } else {
        break;
      }
    }
    while (end > start) {
      const n: RichInlineNode = raw[end - 1];
      if (n.kind === 'br' || (n.kind === 'text' && n.text.trim().length === 0)) {
        end -= 1;
      } else {
        break;
      }
    }
    const sliced: RichInlineNode[] = raw.slice(start, end);
    if (sliced.length === 0) {
      return [];
    }
    // Trim outer spaces on edge text nodes
    if (sliced[0].kind === 'text') {
      sliced[0].text = sliced[0].text.replace(/^\s+/, '');
    }
    if (sliced[sliced.length - 1].kind === 'text') {
      sliced[sliced.length - 1].text = sliced[sliced.length - 1].text.replace(/\s+$/, '');
    }
    // Collapse consecutive <br> runs to at most 2
    const out: RichInlineNode[] = [];
    let brCount: number = 0;
    for (let i: number = 0; i < sliced.length; i++) {
      const cur: RichInlineNode = sliced[i];
      if (cur.kind === 'br') {
        brCount += 1;
        if (brCount <= 2) {
          out.push(cur);
        }
      } else {
        brCount = 0;
        if (cur.kind === 'text' && cur.text.length === 0) {
          continue;
        }
        out.push(cur);
      }
    }
    return out;
  }
}
