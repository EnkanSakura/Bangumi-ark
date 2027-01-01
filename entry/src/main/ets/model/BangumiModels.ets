// ==================== Raw API JSON Interfaces ====================

export interface BgmImagesRaw {
  large?: string;
  common?: string;
  medium?: string;
  small?: string;
  grid?: string;
}

export interface BgmRatingRaw {
  rank?: number;
  total?: number;
  score?: number;
  count?: Record<string, number>;
}

export interface BgmCollectionStatsRaw {
  wish?: number;
  collect?: number;
  doing?: number;
  on_hold?: number;
  dropped?: number;
}

export interface BgmTagRaw {
  name?: string;
  count?: number;
}

export interface BgmInfoboxSubItemRaw {
  k?: string;
  v?: string;
}

export interface BgmInfoboxEntryRaw {
  key?: string;
  value?: string | BgmInfoboxSubItemRaw[];
}

export interface BgmSubjectRaw {
  id?: number;
  type?: number;
  name?: string;
  name_cn?: string;
  summary?: string;
  nsfw?: boolean;
  date?: string;
  air_date?: string;
  air_weekday?: number;
  platform?: string;
  rank?: number;
  eps?: number;
  total_episodes?: number;
  images?: BgmImagesRaw;
  rating?: BgmRatingRaw;
  collection?: BgmCollectionStatsRaw;
  tags?: BgmTagRaw[];
  infobox?: BgmInfoboxEntryRaw[];
}

export interface BgmCalendarWeekdayRaw {
  id?: number;
  en?: string;
  cn?: string;
  ja?: string;
}

export interface BgmCalendarDayRaw {
  weekday?: BgmCalendarWeekdayRaw;
  items?: BgmSubjectRaw[];
}

export interface BgmPagedSubjectsRaw {
  total?: number;
  limit?: number;
  offset?: number;
  data?: BgmSubjectRaw[];
}

export interface BgmEpisodeRaw {
  id?: number;
  type?: number;
  name?: string;
  name_cn?: string;
  sort?: number;
  ep?: number;
  airdate?: string;
  comment?: number;
  duration?: string;
  desc?: string;
  subject_id?: number;
}

export interface BgmPagedEpisodesRaw {
  total?: number;
  limit?: number;
  offset?: number;
  data?: BgmEpisodeRaw[];
}

export interface BgmUserEpisodeItemRaw {
  episode?: BgmEpisodeRaw;
  type?: number;
}

export interface BgmPagedUserEpisodesRaw {
  total?: number;
  limit?: number;
  offset?: number;
  data?: BgmUserEpisodeItemRaw[];
}

export interface BgmCharacterRaw {
  id?: number;
  name?: string;
  relation?: string;
  images?: BgmImagesRaw;
}

export interface BgmCharacterStatRaw {
  comments?: number;
  collects?: number;
}

export interface BgmCharacterDetailRaw {
  id?: number;
  name?: string;
  type?: number;
  summary?: string;
  gender?: string;
  blood_type?: number;
  birth_year?: number;
  birth_mon?: number;
  birth_day?: number;
  images?: BgmImagesRaw;
  stat?: BgmCharacterStatRaw;
  infobox?: BgmInfoboxEntryRaw[];
}

export interface BgmCharacterSubjectRaw {
  id?: number;
  type?: number;
  name?: string;
  name_cn?: string;
  staff?: string;
  image?: string;
}

export interface BgmCharacterPersonRaw {
  id?: number;
  name?: string;
  type?: number;
  subject_id?: number;
  subject_name?: string;
  subject_name_cn?: string;
  staff?: string;
  images?: BgmImagesRaw;
}

export interface BgmPersonRaw {
  id?: number;
  name?: string;
  relation?: string;
  eps?: string;
  images?: BgmImagesRaw;
}

export interface BgmPersonDetailRaw {
  id?: number;
  name?: string;
  type?: number;
  career?: string[];
  summary?: string;
  gender?: string;
  birth_year?: number;
  birth_mon?: number;
  birth_day?: number;
  images?: BgmImagesRaw;
  stat?: BgmCharacterStatRaw;
  infobox?: BgmInfoboxEntryRaw[];
}

export interface BgmPersonSubjectRaw {
  id?: number;
  type?: number;
  name?: string;
  name_cn?: string;
  staff?: string;
  image?: string;
}

export interface BgmPersonCharacterRaw {
  id?: number;
  name?: string;
  type?: number;
  subject_id?: number;
  subject_name?: string;
  subject_name_cn?: string;
  staff?: string;
  images?: BgmImagesRaw;
}

export interface BgmRelatedSubjectRaw {
  id?: number;
  type?: number;
  name?: string;
  name_cn?: string;
  relation?: string;
  images?: BgmImagesRaw;
}

export interface BgmAvatarRaw {
  large?: string;
  medium?: string;
  small?: string;
}

export interface BgmUserRaw {
  id?: number;
  username?: string;
  nickname?: string;
  sign?: string;
  avatar?: BgmAvatarRaw;
}

export interface BgmSlimSubjectRaw {
  id?: number;
  type?: number;
  name?: string;
  name_cn?: string;
  short_summary?: string;
  date?: string;
  eps?: number;
  score?: number;
  rank?: number;
  collection_total?: number;
  images?: BgmImagesRaw;
}

export interface BgmUserCollectionRaw {
  subject_id?: number;
  subject_type?: number;
  rate?: number;
  type?: number;
  comment?: string;
  ep_status?: number;
  vol_status?: number;
  updated_at?: string;
  subject?: BgmSlimSubjectRaw;
}

export interface BgmPagedUserCollectionsRaw {
  total?: number;
  limit?: number;
  offset?: number;
  data?: BgmUserCollectionRaw[];
}

export interface BgmSearchFilterPayload {
  type?: number[];
  nsfw?: boolean;
  air_date?: string[];
  tag?: string[];
}

export interface BgmSearchPayload {
  keyword: string;
  sort: string;
  filter?: BgmSearchFilterPayload;
}

export interface BgmCollectionUpdatePayload {
  type: number;
  rate?: number;
  comment?: string;
}

export interface BgmEpisodeUpdatePayload {
  type: number;
}

export interface BgmBatchEpisodeUpdatePayload {
  episode_id: number[];
  type: number;
}

// ==================== Domain Entity Classes ====================

export class RatingBucket {
  score: number = 10;
  count: number = 0;
  ratio: number = 0;

  constructor(score: number, count: number, ratio: number) {
    this.score = score;
    this.count = count;
    this.ratio = ratio;
  }
}

export class SubjectTagItem {
  name: string = '';
  count: number = 0;

  constructor(name: string, count: number) {
    this.name = name;
    this.count = count;
  }
}

export class InfoboxRow {
  key: string = '';
  value: string = '';

  constructor(key: string, value: string) {
    this.key = key;
    this.value = value;
  }
}

export class SubjectItem {
  id: number = 0;
  subjectType: number = 2;
  name: string = '';
  nameCn: string = '';
  summary: string = '';
  nsfw: boolean = false;
  airDate: string = '';
  airWeekday: number = 0;
  platform: string = '';
  coverUrl: string = '';
  coverLargeUrl: string = '';
  score: number = 0;
  ratingTotal: number = 0;
  rank: number = 0;
  totalEpisodes: number = 0;
  doingCount: number = 0;
  wishCount: number = 0;
  collectCount: number = 0;
  onHoldCount: number = 0;
  droppedCount: number = 0;
  tags: SubjectTagItem[] = [];
  ratingBuckets: RatingBucket[] = [];
  infobox: InfoboxRow[] = [];

  displayTitle(lang: string = 'cn'): string {
    const cn: string = this.nameCn.trim();
    const orig: string = this.name.trim();
    if (lang === 'original') {
      return orig.length > 0 ? orig : cn;
    }
    if (lang === 'bilingual') {
      if (cn.length > 0 && orig.length > 0 && cn !== orig) {
        return `${cn} / ${orig}`;
      }
      return cn.length > 0 ? cn : orig;
    }
    return cn.length > 0 ? cn : orig;
  }

  subTitle(lang: string = 'cn'): string {
    const cn: string = this.nameCn.trim();
    const orig: string = this.name.trim();
    if (lang === 'bilingual') {
      return '';
    }
    if (lang === 'original') {
      return cn.length > 0 && cn !== orig ? cn : '';
    }
    if (cn.length > 0 && orig.length > 0 && orig !== cn) {
      return orig;
    }
    return '';
  }

  scoreText(): string {
    return this.score > 0 ? this.score.toFixed(1) : '暂无';
  }
}

export class CalendarDayGroup {
  weekdayId: number = 1;
  cnName: string = '星期一';
  enName: string = 'Mon';
  items: SubjectItem[] = [];
}

export class EpisodeItem {
  id: number = 0;
  subjectId: number = 0;
  epType: number = 0;
  sort: number = 0;
  epNumber: number = 0;
  name: string = '';
  nameCn: string = '';
  airDate: string = '';
  duration: string = '';
  commentCount: number = 0;
  desc: string = '';
  userStatus: number = 0;

  displayNumber(): string {
    if (this.epType === 1) {
      return `SP${this.sort}`;
    }
    if (this.epNumber > 0) {
      return `${this.epNumber}`;
    }
    return `${this.sort}`;
  }

  displayTitle(lang: string = 'cn'): string {
    const cn: string = this.nameCn.trim();
    const orig: string = this.name.trim();
    if (lang === 'original') {
      return orig.length > 0 ? orig : (cn.length > 0 ? cn : `第 ${this.displayNumber()} 话`);
    }
    if (lang === 'bilingual' && cn.length > 0 && orig.length > 0 && cn !== orig) {
      return `${cn} / ${orig}`;
    }
    return cn.length > 0 ? cn : (orig.length > 0 ? orig : `第 ${this.displayNumber()} 话`);
  }

  isAired(): boolean {
    if (this.airDate.length < 10) {
      return true;
    }
    const now: Date = new Date();
    const y: string = `${now.getFullYear()}`;
    const m: string = `${now.getMonth() + 1}`.padStart(2, '0');
    const d: string = `${now.getDate()}`.padStart(2, '0');
    const todayStr: string = `${y}-${m}-${d}`;
    return this.airDate <= todayStr;
  }
}

export class CharacterItem {
  id: number = 0;
  name: string = '';
  relation: string = '';
  avatarUrl: string = '';
}

export class CharacterSubjectWork {
  subjectId: number = 0;
  subjectType: number = 2;
  name: string = '';
  nameCn: string = '';
  staffRole: string = '';
  coverUrl: string = '';

  displayTitle(lang: string = 'cn'): string {
    if (lang === 'original') {
      return this.name.length > 0 ? this.name : this.nameCn;
    }
    return this.nameCn.length > 0 ? this.nameCn : this.name;
  }
}

export class CharacterVoiceActor {
  personId: number = 0;
  name: string = '';
  avatarUrl: string = '';
  subjectId: number = 0;
  subjectTitle: string = '';
  roleText: string = '';
}

export class CharacterDetailData {
  id: number = 0;
  name: string = '';
  summary: string = '';
  avatarUrl: string = '';
  avatarLargeUrl: string = '';
  gender: string = '';
  birthdayText: string = '';
  collectsCount: number = 0;
  commentsCount: number = 0;
  infobox: InfoboxRow[] = [];
}

export class StaffItem {
  id: number = 0;
  name: string = '';
  relation: string = '';
  avatarUrl: string = '';
  eps: string = '';
}

export class PersonSubjectWork {
  subjectId: number = 0;
  subjectType: number = 2;
  name: string = '';
  nameCn: string = '';
  staffRole: string = '';
  coverUrl: string = '';

  displayTitle(lang: string = 'cn'): string {
    if (lang === 'original') {
      return this.name.length > 0 ? this.name : this.nameCn;
    }
    return this.nameCn.length > 0 ? this.nameCn : this.name;
  }
}

export class PersonVoicedCharacter {
  characterId: number = 0;
  name: string = '';
  avatarUrl: string = '';
  subjectId: number = 0;
  subjectTitle: string = '';
  roleText: string = '';
}

export class PersonDetailData {
  id: number = 0;
  name: string = '';
  summary: string = '';
  avatarUrl: string = '';
  avatarLargeUrl: string = '';
  careers: string[] = [];
  gender: string = '';
  birthdayText: string = '';
  collectsCount: number = 0;
  commentsCount: number = 0;
  infobox: InfoboxRow[] = [];
}

export class SubjectCommentItem {
  id: string = '';
  userName: string = '';
  userAvatar: string = '';
  rating: number = 0;
  statusText: string = '';
  timeText: string = '';
  content: string = '';
}

export class RelatedSubjectItem {
  id: number = 0;
  subjectType: number = 2;
  name: string = '';
  nameCn: string = '';
  relation: string = '';
  coverUrl: string = '';

  displayTitle(lang: string = 'cn'): string {
    if (lang === 'original') {
      return this.name.length > 0 ? this.name : this.nameCn;
    }
    return this.nameCn.length > 0 ? this.nameCn : this.name;
  }
}

export class UserProfile {
  id: number = 0;
  username: string = '';
  nickname: string = '';
  sign: string = '';
  avatarUrl: string = '';

  displayName(): string {
    return this.nickname.length > 0 ? this.nickname : this.username;
  }
}

export class UserCollectionItem {
  subjectId: number = 0;
  subjectType: number = 2;
  collectionType: number = 3;
  rate: number = 0;
  comment: string = '';
  epStatus: number = 0;
  updatedAt: string = '';
  subjectName: string = '';
  subjectNameCn: string = '';
  coverUrl: string = '';
  totalEpisodes: number = 0;
  score: number = 0;
  rank: number = 0;
  airDate: string = '';

  displayTitle(lang: string = 'cn'): string {
    if (lang === 'original') {
      return this.subjectName.length > 0 ? this.subjectName : this.subjectNameCn;
    }
    if (lang === 'bilingual' && this.subjectNameCn.length > 0 && this.subjectName.length > 0 &&
      this.subjectNameCn !== this.subjectName) {
      return `${this.subjectNameCn} / ${this.subjectName}`;
    }
    return this.subjectNameCn.length > 0 ? this.subjectNameCn : this.subjectName;
  }
}

export class LocalTrackedRecord {
  subjectId: number = 0;
  subjectType: number = 2;
  name: string = '';
  nameCn: string = '';
  coverUrl: string = '';
  totalEpisodes: number = 12;
  watchedEpIds: number[] = [];
  wishEpIds: number[] = [];
  droppedEpIds: number[] = [];
  updatedAt: number = 0;
}

export class RakuenTopicItem {
  id: string = '';
  topicType: string = 'group';
  title: string = '';
  replyCount: number = 0;
  authorName: string = '';
  avatarUrl: string = '';
  sourceName: string = '';
  timeText: string = '';
  webUrl: string = '';
}

export class ReactionItem {
  value: string = '';
  emojiUrl: string = '';
  label: string = '';
  count: number = 0;
  selected: boolean = false;
}

export class TopicReplyItem {
  postId: string = '';
  floorText: string = '';
  authorName: string = '';
  avatarUrl: string = '';
  timeText: string = '';
  content: string = '';
  isSubReply: boolean = false;
  contentHtml?: string;
  reactions?: ReactionItem[];
}

export class TopicDetailData {
  topicId: string = '';
  topicType: string = 'group';
  title: string = '';
  groupName: string = '';
  authorName: string = '';
  authorAvatar: string = '';
  createdAt: string = '';
  content: string = '';
  webUrl: string = '';
  replies: TopicReplyItem[] = [];
  contentHtml?: string;
  reactions?: ReactionItem[];
}

export class EpisodeDiscussionData {
  episode: EpisodeItem = new EpisodeItem();
  webUrl: string = '';
  replies: TopicReplyItem[] = [];
}

export interface CapsuleCategoryOption {
  key: string;
  label: string;
}

export const CAPSULE_CATEGORY_OPTIONS: CapsuleCategoryOption[] = [
  { key: 'all', label: '全部' },
  { key: 'say', label: '吐槽' },
  { key: 'subject', label: '收藏' },
  { key: 'progress', label: '进度' },
  { key: 'blog', label: '日志' },
  { key: 'mono', label: '人物' },
  { key: 'relation', label: '好友' },
  { key: 'group', label: '小组' },
  { key: 'wiki', label: '维基' },
  { key: 'index', label: '目录' }
];

export type CapsuleScope = 'all' | 'friends' | 'self';

export interface TimelineActorHint {
  id?: string;
  name?: string;
  avatar?: string;
}

export interface TimelineTargetItem {
  kind: string;
  id: number;
  slug: string;
  title: string;
  subtitle: string;
  image: string;
  topicType: string;
  webUrl: string;
}

export function normalizeCapsuleCategory(key: string): string {
  const trimmed: string = key.trim();
  for (let i: number = 0; i < CAPSULE_CATEGORY_OPTIONS.length; i++) {
    if (CAPSULE_CATEGORY_OPTIONS[i].key === trimmed) {
      return trimmed;
    }
  }
  return 'all';
}

export class PaginationInfo {
  currentPage: number = 1;
  totalPages: number = 1;
  hasMore: boolean = false;
}

export class TimelineEventItem {
  id: string = '';
  userName: string = '';
  userAvatar: string = '';
  actionText: string = '';
  subjectId: number = 0;
  subjectTitle: string = '';
  subjectCover: string = '';
  commentQuote: string = '';
  timeText: string = '';
  eventKind?: string;
  blogId?: number;
  blogTitle?: string;
  characterId?: number;
  personId?: number;
  groupSlug?: string;
  groupName?: string;
  catalogId?: number;
  catalogTitle?: string;
  topicId?: number;
  topicType?: string;
  topicTitle?: string;
  targetUserId?: string;
  targetUserName?: string;
  eventImage?: string;
  webUrl?: string;
  targets?: TimelineTargetItem[];
}

export class TimelinePageData {
  items: TimelineEventItem[] = [];
  currentPage: number = 1;
  totalPages: number = 1;
  hasMore: boolean = false;
}

// ==================== Channel & Discovery Feature Entities ====================

export class ChannelFeaturedItem {
  subjectId: number = 0;
  subjectType: number = 2;
  name: string = '';
  coverUrl: string = '';
  followText: string = '';
}

export class ChannelFriendActivityItem {
  subjectId: number = 0;
  subjectName: string = '';
  coverUrl: string = '';
  userId: string = '';
  userName: string = '';
  actionText: string = '';
  isFallbackPublic: boolean = false;
}

export class ChannelBlogItem {
  id: string = '';
  title: string = '';
  coverUrl: string = '';
  authorName: string = '';
  subjectId: number = 0;
  subjectTitle: string = '';
  timeText: string = '';
  replyText: string = '';
  summary: string = '';
  webUrl: string = '';
}

export class ChannelDiscussItem {
  topicId: string = '';
  topicType: string = 'subject';
  title: string = '';
  replyCount: number = 0;
  subjectId: number = 0;
  subjectTitle: string = '';
  userName: string = '';
  timeText: string = '';
  webUrl: string = '';
}

export class ChannelTagItem {
  name: string = '';
  count: number = 0;
  level: number = 8;
}

export class ChannelPageData {
  slug: string = 'anime';
  rank: ChannelFeaturedItem[] = [];
  friends: ChannelFriendActivityItem[] = [];
  friendsFromFallback: boolean = false;
  blogs: ChannelBlogItem[] = [];
  discuss: ChannelDiscussItem[] = [];
  tags: ChannelTagItem[] = [];
}

export class SubjectTopicItem {
  topicId: string = '';
  title: string = '';
  authorName: string = '';
  replyCount: number = 0;
  timeText: string = '';
  webUrl: string = '';
}

export class SubjectBoardData {
  blogs: ChannelBlogItem[] = [];
  topics: SubjectTopicItem[] = [];
}

export class SubjectReviewsPageData {
  items: ChannelBlogItem[] = [];
  currentPage: number = 1;
  totalPages: number = 1;
  hasMore: boolean = false;
}

export class SubjectTopicsFullData {
  items: SubjectTopicItem[] = [];
  fetchedAtMs: number = 0;
}

export interface AnitabiPointRaw {
  id?: string;
  cn?: string;
  name?: string;
  image?: string;
  ep?: number;
  s?: number;
  geo?: number[];
  origin?: string;
  originURL?: string;
}

export interface AnitabiSubjectRaw {
  id?: number;
  cn?: string;
  title?: string;
  city?: string;
  cover?: string;
  color?: string;
  pointsLength?: number;
  imagesLength?: number;
  litePoints?: AnitabiPointRaw[];
}

export class AnitabiPointItem {
  id: string = '';
  cn: string = '';
  name: string = '';
  imageUrl: string = '';
  ep: number = 0;
  seconds: number = 0;
  lat: number = 0;
  lng: number = 0;
  origin: string = '';
  originUrl: string = '';

  displayName(): string {
    return this.cn.trim().length > 0 ? this.cn.trim() : this.name.trim();
  }

  epLabel(): string {
    if (this.ep <= 0 && this.seconds <= 0) {
      return '';
    }
    const epPart: string = this.ep > 0 ? `EP.${this.ep}` : '';
    if (this.seconds <= 0) {
      return epPart;
    }
    const mins: number = Math.floor(this.seconds / 60);
    const secs: number = Math.floor(this.seconds % 60);
    const secStr: string = `${secs}`.padStart(2, '0');
    return epPart.length > 0 ? `${epPart} · ${mins}:${secStr}` : `${mins}:${secStr}`;
  }
}

export class AnitabiSubjectData {
  subjectId: number = 0;
  city: string = '';
  pointsLength: number = 0;
  imagesLength: number = 0;
  points: AnitabiPointItem[] = [];
  mapUrl: string = '';
}

export class CatalogItem {
  id: string = '';
  title: string = '';
  authorName: string = '';
  authorAvatar: string = '';
  createdAt: string = '';
  itemCount: number = 0;
  summary: string = '';
  webUrl: string = '';
}

export class GroupItem {
  slug: string = '';
  name: string = '';
  iconUrl: string = '';
  memberText: string = '';
  webUrl: string = '';
}

export class YearbookItem {
  subjectId: number = 0;
  title: string = '';
  coverUrl: string = '';
  rankText: string = '';
  scoreText: string = '';
}

export class YearbookSection {
  title: string = '';
  subtitle: string = '';
  items: YearbookItem[] = [];
}

export class CatalogDetailData {
  id: string = '';
  title: string = '';
  description: string = '';
  creatorName: string = '';
  creatorAvatar: string = '';
  totalCount: number = 0;
  webUrl: string = '';
  subjects: SubjectItem[] = [];
}

export class BlogDetailData {
  id: string = '';
  title: string = '';
  authorName: string = '';
  authorAvatar: string = '';
  createdAt: string = '';
  content: string = '';
  subjectId: number = 0;
  subjectTitle: string = '';
  webUrl: string = '';
  replies: TopicReplyItem[] = [];
  contentHtml?: string;
  reactions?: ReactionItem[];
}

export class GroupTopicSummary {
  topicId: string = '';
  title: string = '';
  authorName: string = '';
  replyCount: number = 0;
  lastPostTime: string = '';
  webUrl: string = '';
}

export class GroupDetailData {
  slug: string = '';
  name: string = '';
  iconUrl: string = '';
  description: string = '';
  memberText: string = '';
  webUrl: string = '';
  topics: GroupTopicSummary[] = [];
}

export interface BgmIndexCreatorRaw {
  username?: string;
  nickname?: string;
  avatar?: BgmAvatarRaw;
}

export interface BgmIndexMetaRaw {
  id?: number;
  title?: string;
  desc?: string;
  total?: number;
  creator?: BgmIndexCreatorRaw;
}

export interface BgmIndexSubjectRaw {
  id?: number;
  type?: number;
  name?: string;
  name_cn?: string;
  date?: string;
  comment?: string;
  images?: BgmImagesRaw;
}

export interface BgmPagedIndexSubjectsRaw {
  total?: number;
  limit?: number;
  offset?: number;
  data?: BgmIndexSubjectRaw[];
}

// ==================== Navigation Route Params ====================

export interface SubjectDetailRouteParam {
  subjectId: number;
  titleHint: string;
  coverHint: string;
  sourceCardId?: string;
}

export interface TopicDetailRouteParam {
  topicId: string;
  topicType: string;
  titleHint: string;
  sourceHint: string;
  webUrl: string;
}

export interface EpisodeDetailRouteParam {
  episodeId: number;
  subjectId: number;
  subjectTitle: string;
  epNumberText: string;
  epTitleHint: string;
}

export interface CharacterDetailRouteParam {
  characterId: number;
  nameHint: string;
  avatarHint: string;
}

export interface PersonDetailRouteParam {
  personId: number;
  nameHint: string;
  avatarHint: string;
}

export interface ChannelRouteParam {
  channelSlug: string;
}

export interface RankListRouteParam {
  initialTypeCode?: number;
}

export interface NewSeasonRouteParam {
  initialYearMonth?: string;
}

export interface TagBrowserRouteParam {
  channelSlug?: string;
  initialTag?: string;
}

export interface BlogListRouteParam {
  channelSlug?: string;
}

export interface CatalogDetailRouteParam {
  catalogId: string;
  titleHint: string;
  authorHint: string;
  webUrl: string;
}

export interface BlogDetailRouteParam {
  blogId: string;
  titleHint: string;
  authorHint: string;
  subjectIdHint: number;
  subjectTitleHint: string;
  webUrl: string;
}

export interface GroupDetailRouteParam {
  groupSlug: string;
  nameHint: string;
  iconHint: string;
  memberHint: string;
  webUrl: string;
}