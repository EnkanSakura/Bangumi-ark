import { ApiConstants, EpisodeStatusCode } from '../common/Constants';
import { HttpClient, HttpResult } from '../utils/HttpClient';
import { HtmlParser } from '../utils/HtmlParser';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { PreferencesStore, PrefKeys } from '../utils/PreferencesStore';
import { ResponseCacheStore } from '../utils/ResponseCacheStore';
import { AppSettings } from './AppSettings';
import {
  AnitabiPointItem,
  AnitabiPointRaw,
  AnitabiSubjectData,
  AnitabiSubjectRaw,
  BgmBatchEpisodeUpdatePayload,
  BgmCalendarDayRaw,
  BgmCharacterDetailRaw,
  BgmCharacterPersonRaw,
  BgmCharacterRaw,
  BgmCharacterSubjectRaw,
  BgmCollectionUpdatePayload,
  BgmEpisodeRaw,
  BgmEpisodeUpdatePayload,
  BgmImagesRaw,
  BgmIndexMetaRaw,
  BgmInfoboxEntryRaw,
  BgmInfoboxSubItemRaw,
  BgmPagedEpisodesRaw,
  BgmPagedIndexSubjectsRaw,
  BgmPagedSubjectsRaw,
  BgmPagedUserCollectionsRaw,
  BgmPagedUserEpisodesRaw,
  BgmPersonCharacterRaw,
  BgmPersonDetailRaw,
  BgmPersonRaw,
  BgmPersonSubjectRaw,
  BgmRelatedSubjectRaw,
  BgmSearchFilterPayload,
  BgmSearchPayload,
  BgmSubjectRaw,
  BgmUserCollectionRaw,
  BgmUserRaw,
  BlogDetailData,
  CalendarDayGroup,
  CapsuleScope,
  CatalogDetailData,
  CatalogItem,
  ChannelBlogItem,
  ChannelFeaturedItem,
  ChannelFriendActivityItem,
  ChannelPageData,
  ChannelTagItem,
  CharacterDetailData,
  CharacterItem,
  CharacterSubjectWork,
  CharacterVoiceActor,
  EpisodeDiscussionData,
  EpisodeItem,
  GroupDetailData,
  GroupItem,
  InfoboxRow,
  LocalTrackedRecord,
  PaginationInfo,
  PersonDetailData,
  PersonSubjectWork,
  PersonVoicedCharacter,
  RakuenTopicItem,
  RatingBucket,
  RelatedSubjectItem,
  StaffItem,
  SubjectBoardData,
  SubjectCommentItem,
  SubjectItem,
  SubjectReviewsPageData,
  SubjectTagItem,
  SubjectTopicItem,
  TimelineActorHint,
  TimelineEventItem,
  TimelinePageData,
  TopicDetailData,
  TopicReplyItem,
  UserCollectionItem,
  UserProfile,
  YearbookSection,
  normalizeCapsuleCategory
} from './BangumiModels';

export class RepoResponse<T> {
  ok: boolean = false;
  data: T;
  errorMessage: string = '';
  statusCode: number = 0;

  constructor(ok: boolean, data: T, errorMessage: string = '', statusCode: number = 0) {
    this.ok = ok;
    this.data = data;
    this.errorMessage = errorMessage;
    this.statusCode = statusCode;
  }
}

export class PagedResult<T> {
  total: number = 0;
  items: T[] = [];

  constructor(total: number, items: T[]) {
    this.total = total;
    this.items = items;
  }
}

interface LocalTrackedRecordRaw {
  subjectId?: number;
  subjectType?: number;
  name?: string;
  nameCn?: string;
  coverUrl?: string;
  totalEpisodes?: number;
  watchedEpIds?: number[];
  wishEpIds?: number[];
  droppedEpIds?: number[];
  updatedAt?: number;
}

export class BangumiRepository {
  private static currentSettings(): AppSettings {
    const raw: string = PreferencesStore.getString(PrefKeys.APP_SETTINGS, '');
    return AppSettings.fromJson(raw);
  }

  private static currentWebBase(): string {
    return BangumiRepository.currentSettings().webBaseUrl();
  }

  private static pickCover(images: BgmImagesRaw | undefined | null, preferLarge: boolean): string {
    if (images === undefined || images === null) {
      return '';
    }
    const settings: AppSettings = BangumiRepository.currentSettings();
    const quality: string = preferLarge ? 'high' : settings.imageQuality;
    const raw: string = ImmersiveHelper.pickImageUrl(
      images.large ?? '',
      images.common ?? '',
      images.medium ?? images.small ?? images.grid ?? '',
      quality
    );
    return HtmlParser.normalizeImageUrl(raw, settings.webBaseUrl());
  }

  private static parseInfobox(rawList: BgmInfoboxEntryRaw[] | undefined | null, maxRows: number = 18): InfoboxRow[] {
    const rows: InfoboxRow[] = [];
    if (rawList === undefined || rawList === null || !Array.isArray(rawList)) {
      return rows;
    }
    for (let i: number = 0; i < rawList.length && rows.length < maxRows; i++) {
      const entry: BgmInfoboxEntryRaw = rawList[i];
      const key: string = (entry.key ?? '').trim();
      if (key.length === 0 || entry.value === undefined || entry.value === null) {
        continue;
      }
      if (typeof entry.value === 'string') {
        const v: string = entry.value.trim();
        if (v.length > 0) {
          rows.push(new InfoboxRow(key, v));
        }
      } else if (Array.isArray(entry.value)) {
        const subParts: string[] = [];
        const arr: BgmInfoboxSubItemRaw[] = entry.value as BgmInfoboxSubItemRaw[];
        for (let j: number = 0; j < arr.length; j++) {
          const sv: string = (arr[j].v ?? '').trim();
          const sk: string = (arr[j].k ?? '').trim();
          if (sv.length > 0) {
            subParts.push(sk.length > 0 ? `${sk}: ${sv}` : sv);
          }
        }
        if (subParts.length > 0) {
          rows.push(new InfoboxRow(key, subParts.join(' / ')));
        }
      }
    }
    return rows;
  }

  private static formatBirthday(y: number | undefined, m: number | undefined, d: number | undefined): string {
    const parts: string[] = [];
    if (y !== undefined && y > 0) {
      parts.push(`${y}年`);
    }
    if (m !== undefined && m > 0) {
      parts.push(`${m}月`);
    }
    if (d !== undefined && d > 0) {
      parts.push(`${d}日`);
    }
    return parts.join('');
  }

  private static buildRatingBuckets(count: Record<string, number> | undefined | null, total: number): RatingBucket[] {
    const scores: number[] = [10, 9, 8, 7, 6, 5, 4, 3, 2, 1];
    const counts: number[] = [];
    let maxVal: number = 1;
    for (let i: number = 0; i < scores.length; i++) {
      const key: string = `${scores[i]}`;
      const val: number = count !== undefined && count !== null && count[key] !== undefined && count[key] !== null
        ? count[key]
        : 0;
      counts.push(val);
      if (val > maxVal) {
        maxVal = val;
      }
    }
    const buckets: RatingBucket[] = [];
    for (let i: number = 0; i < scores.length; i++) {
      const ratio: number = total > 0 ? counts[i] / maxVal : 0;
      buckets.push(new RatingBucket(scores[i], counts[i], ratio));
    }
    return buckets;
  }

  private static mapSubject(raw: BgmSubjectRaw): SubjectItem {
    const item: SubjectItem = new SubjectItem();
    item.id = raw.id ?? 0;
    item.subjectType = raw.type ?? 2;
    item.name = raw.name ?? '';
    item.nameCn = raw.name_cn ?? '';
    item.summary = (raw.summary ?? '').trim();
    item.nsfw = raw.nsfw ?? false;
    item.airDate = raw.date ?? raw.air_date ?? '';
    item.airWeekday = raw.air_weekday ?? 0;
    item.platform = raw.platform ?? '';
    item.coverUrl = BangumiRepository.pickCover(raw.images, false);
    item.coverLargeUrl = BangumiRepository.pickCover(raw.images, true);
    const hasRating: boolean = raw.rating !== undefined && raw.rating !== null;
    item.score = hasRating ? (raw.rating?.score ?? 0) : 0;
    item.ratingTotal = hasRating ? (raw.rating?.total ?? 0) : 0;
    item.rank = hasRating ? (raw.rating?.rank ?? raw.rank ?? 0) : (raw.rank ?? 0);
    item.totalEpisodes = raw.total_episodes ?? raw.eps ?? 0;
    const hasCol: boolean = raw.collection !== undefined && raw.collection !== null;
    item.doingCount = hasCol ? (raw.collection?.doing ?? 0) : 0;
    item.wishCount = hasCol ? (raw.collection?.wish ?? 0) : 0;
    item.collectCount = hasCol ? (raw.collection?.collect ?? 0) : 0;
    item.onHoldCount = hasCol ? (raw.collection?.on_hold ?? 0) : 0;
    item.droppedCount = hasCol ? (raw.collection?.dropped ?? 0) : 0;
    item.ratingBuckets = BangumiRepository.buildRatingBuckets(hasRating ? raw.rating?.count : undefined, item.ratingTotal);
    item.infobox = BangumiRepository.parseInfobox(raw.infobox, 200);

    if (raw.tags !== undefined && raw.tags !== null && Array.isArray(raw.tags)) {
      const list: SubjectTagItem[] = [];
      const maxTags: number = Math.min(raw.tags.length, 16);
      for (let i: number = 0; i < maxTags; i++) {
        const t = raw.tags[i];
        if (t !== undefined && t !== null && t.name !== undefined && t.name !== null && t.name.length > 0) {
          list.push(new SubjectTagItem(t.name, t.count ?? 0));
        }
      }
      item.tags = list;
    }
    return item;
  }

  private static mapEpisode(raw: BgmEpisodeRaw, userStatus: number): EpisodeItem {
    const ep: EpisodeItem = new EpisodeItem();
    ep.id = raw.id ?? 0;
    ep.subjectId = raw.subject_id ?? 0;
    ep.epType = raw.type ?? 0;
    ep.sort = raw.sort ?? 0;
    ep.epNumber = raw.ep ?? raw.sort ?? 0;
    ep.name = raw.name ?? '';
    ep.nameCn = raw.name_cn ?? '';
    ep.airDate = raw.airdate ?? '';
    ep.duration = raw.duration ?? '';
    ep.commentCount = raw.comment ?? 0;
    ep.desc = (raw.desc ?? '').trim();
    ep.userStatus = userStatus;
    return ep;
  }

  private static mapUser(raw: BgmUserRaw): UserProfile {
    const profile: UserProfile = new UserProfile();
    profile.id = raw.id ?? 0;
    profile.username = raw.username ?? '';
    profile.nickname = raw.nickname ?? '';
    profile.sign = (raw.sign ?? '').trim();
    profile.avatarUrl = HtmlParser.normalizeImageUrl(
      raw.avatar?.large ?? raw.avatar?.medium ?? raw.avatar?.small ?? '',
      BangumiRepository.currentWebBase()
    );
    return profile;
  }

  private static mapUserCollection(raw: BgmUserCollectionRaw): UserCollectionItem {
    const item: UserCollectionItem = new UserCollectionItem();
    item.subjectId = raw.subject_id ?? raw.subject?.id ?? 0;
    item.subjectType = raw.subject_type ?? raw.subject?.type ?? 2;
    item.collectionType = raw.type ?? 3;
    item.rate = raw.rate ?? 0;
    item.comment = raw.comment ?? '';
    item.epStatus = raw.ep_status ?? 0;
    item.updatedAt = raw.updated_at ?? '';
    item.subjectName = raw.subject?.name ?? '';
    item.subjectNameCn = raw.subject?.name_cn ?? '';
    item.coverUrl = BangumiRepository.pickCover(raw.subject?.images, false);
    item.totalEpisodes = raw.subject?.eps ?? 0;
    item.score = raw.subject?.score ?? 0;
    item.rank = raw.subject?.rank ?? 0;
    item.airDate = raw.subject?.date ?? '';
    return item;
  }

  static async fetchCalendar(): Promise<RepoResponse<CalendarDayGroup[]>> {
    const res: HttpResult = await HttpClient.getJson(`${ApiConstants.API_BASE}/calendar`);
    if (!res.ok) {
      return new RepoResponse<CalendarDayGroup[]>(false, [], res.errorMessage);
    }
    try {
      const settings: AppSettings = BangumiRepository.currentSettings();
      const rawDays: BgmCalendarDayRaw[] = JSON.parse(res.body) as BgmCalendarDayRaw[];
      const groups: CalendarDayGroup[] = [];
      for (let i: number = 0; i < rawDays.length; i++) {
        const d: BgmCalendarDayRaw = rawDays[i];
        const group: CalendarDayGroup = new CalendarDayGroup();
        group.weekdayId = d.weekday?.id ?? (i + 1);
        group.cnName = d.weekday?.cn ?? `星期${i + 1}`;
        group.enName = d.weekday?.en ?? '';
        const mappedItems: SubjectItem[] = [];
        if (d.items !== undefined && d.items !== null && Array.isArray(d.items)) {
          for (let j: number = 0; j < d.items.length; j++) {
            const rawItem = d.items[j];
            if (rawItem !== undefined && rawItem !== null) {
              const subj: SubjectItem = BangumiRepository.mapSubject(rawItem);
              if (!settings.filterNsfw || !subj.nsfw) {
                mappedItems.push(subj);
              }
            }
          }
        }
        group.items = mappedItems;
        groups.push(group);
      }
      return new RepoResponse<CalendarDayGroup[]>(true, groups);
    } catch (e) {
      return new RepoResponse<CalendarDayGroup[]>(false, [], '解析每日放送数据失败');
    }
  }

  static async fetchRankedSubjects(
    subjectType: number,
    limit: number = 20,
    offset: number = 0
  ): Promise<RepoResponse<PagedResult<SubjectItem>>> {
    const url: string = `${ApiConstants.API_BASE}/v0/subjects?type=${subjectType}&sort=rank&limit=${limit}&offset=${offset}`;
    const res: HttpResult = await HttpClient.getJson(url);
    if (!res.ok) {
      return new RepoResponse<PagedResult<SubjectItem>>(false, new PagedResult<SubjectItem>(0, []), res.errorMessage);
    }
    try {
      const settings: AppSettings = BangumiRepository.currentSettings();
      const parsed: BgmPagedSubjectsRaw = JSON.parse(res.body) as BgmPagedSubjectsRaw;
      const items: SubjectItem[] = [];
      if (parsed.data !== undefined && Array.isArray(parsed.data)) {
        for (let i: number = 0; i < parsed.data.length; i++) {
          const subj: SubjectItem = BangumiRepository.mapSubject(parsed.data[i]);
          if (!settings.filterNsfw || !subj.nsfw) {
            items.push(subj);
          }
        }
      }
      return new RepoResponse<PagedResult<SubjectItem>>(true, new PagedResult<SubjectItem>(parsed.total ?? items.length, items));
    } catch (e) {
      return new RepoResponse<PagedResult<SubjectItem>>(false, new PagedResult<SubjectItem>(0, []), '解析排行榜数据失败');
    }
  }

  static async searchSubjects(
    keyword: string,
    subjectType: number,
    sort: string = 'match',
    limit: number = 20,
    offset: number = 0
  ): Promise<RepoResponse<PagedResult<SubjectItem>>> {
    const settings: AppSettings = BangumiRepository.currentSettings();
    const url: string = `${ApiConstants.API_BASE}/v0/search/subjects?limit=${limit}&offset=${offset}`;
    const filterObj: BgmSearchFilterPayload = {};
    let hasFilter: boolean = false;
    if (subjectType > 0) {
      filterObj.type = [subjectType];
      hasFilter = true;
    }
    if (settings.filterNsfw) {
      filterObj.nsfw = false;
      hasFilter = true;
    }
    const payload: BgmSearchPayload = {
      keyword: keyword.trim(),
      sort: sort
    };
    if (hasFilter) {
      payload.filter = filterObj;
    }
    const res: HttpResult = await HttpClient.postJson(url, JSON.stringify(payload));
    if (!res.ok) {
      return new RepoResponse<PagedResult<SubjectItem>>(false, new PagedResult<SubjectItem>(0, []), res.errorMessage);
    }
    try {
      const parsed: BgmPagedSubjectsRaw = JSON.parse(res.body) as BgmPagedSubjectsRaw;
      const items: SubjectItem[] = [];
      if (parsed.data !== undefined && Array.isArray(parsed.data)) {
        for (let i: number = 0; i < parsed.data.length; i++) {
          const subj: SubjectItem = BangumiRepository.mapSubject(parsed.data[i]);
          if (!settings.filterNsfw || !subj.nsfw) {
            items.push(subj);
          }
        }
      }
      return new RepoResponse<PagedResult<SubjectItem>>(true, new PagedResult<SubjectItem>(parsed.total ?? items.length, items));
    } catch (e) {
      return new RepoResponse<PagedResult<SubjectItem>>(false, new PagedResult<SubjectItem>(0, []), '解析搜索结果失败');
    }
  }

  static async fetchSubjectDetail(subjectId: number, token: string = ''): Promise<RepoResponse<SubjectItem | null>> {
    const res: HttpResult = await HttpClient.getJson(`${ApiConstants.API_BASE}/v0/subjects/${subjectId}`, token);
    if (!res.ok) {
      return new RepoResponse<SubjectItem | null>(false, null, res.errorMessage);
    }
    try {
      const raw: BgmSubjectRaw = JSON.parse(res.body) as BgmSubjectRaw;
      return new RepoResponse<SubjectItem | null>(true, BangumiRepository.mapSubject(raw));
    } catch (e) {
      return new RepoResponse<SubjectItem | null>(false, null, '解析条目详情失败');
    }
  }

  static async fetchSubjectEpisodes(
    subjectId: number,
    limit: number = 50,
    offset: number = 0
  ): Promise<RepoResponse<EpisodeItem[]>> {
    const url: string = `${ApiConstants.API_BASE}/v0/episodes?subject_id=${subjectId}&type=0&limit=${limit}&offset=${offset}`;
    const res: HttpResult = await HttpClient.getJson(url);
    if (!res.ok) {
      return new RepoResponse<EpisodeItem[]>(false, [], res.errorMessage);
    }
    try {
      const parsed: BgmPagedEpisodesRaw = JSON.parse(res.body) as BgmPagedEpisodesRaw;
      const eps: EpisodeItem[] = [];
      if (parsed.data !== undefined && Array.isArray(parsed.data)) {
        for (let i: number = 0; i < parsed.data.length; i++) {
          eps.push(BangumiRepository.mapEpisode(parsed.data[i], EpisodeStatusCode.NOT_COLLECTED));
        }
      }
      return new RepoResponse<EpisodeItem[]>(true, eps);
    } catch (e) {
      return new RepoResponse<EpisodeItem[]>(false, [], '解析章节列表失败');
    }
  }

  static async fetchEpisodeDetail(episodeId: number): Promise<RepoResponse<EpisodeItem | null>> {
    const res: HttpResult = await HttpClient.getJson(`${ApiConstants.API_BASE}/v0/episodes/${episodeId}`);
    if (!res.ok) {
      return new RepoResponse<EpisodeItem | null>(false, null, res.errorMessage);
    }
    try {
      const raw: BgmEpisodeRaw = JSON.parse(res.body) as BgmEpisodeRaw;
      return new RepoResponse<EpisodeItem | null>(true, BangumiRepository.mapEpisode(raw, 0));
    } catch (e) {
      return new RepoResponse<EpisodeItem | null>(false, null, '解析单集详情失败');
    }
  }

  static async fetchEpisodeDiscussion(episodeId: number): Promise<RepoResponse<EpisodeDiscussionData>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const epUrl: string = `${webBase}/ep/${episodeId}`;
    const results: [RepoResponse<EpisodeItem | null>, HttpResult] = await Promise.all([
      BangumiRepository.fetchEpisodeDetail(episodeId),
      HttpClient.getHtml(epUrl)
    ]);
    const data: EpisodeDiscussionData = new EpisodeDiscussionData();
    data.webUrl = epUrl;
    if (results[0].ok && results[0].data !== null) {
      data.episode = results[0].data;
    } else {
      data.episode.id = episodeId;
    }
    if (results[1].ok) {
      data.replies = HtmlParser.parseEpisodeReplies(results[1].body, webBase);
    }
    const ok: boolean = results[0].ok || results[1].ok;
    const errMsg: string = !ok ? (results[1].errorMessage.length > 0 ? results[1].errorMessage : results[0].errorMessage) : '';
    return new RepoResponse<EpisodeDiscussionData>(ok, data, errMsg);
  }

  static async fetchUserSubjectEpisodes(
    subjectId: number,
    token: string,
    limit: number = 50
  ): Promise<RepoResponse<EpisodeItem[]>> {
    const url: string = `${ApiConstants.API_BASE}/v0/users/-/collections/${subjectId}/episodes?episode_type=0&limit=${limit}&offset=0`;
    const res: HttpResult = await HttpClient.getJson(url, token);
    if (!res.ok) {
      return new RepoResponse<EpisodeItem[]>(false, [], res.errorMessage);
    }
    try {
      const parsed: BgmPagedUserEpisodesRaw = JSON.parse(res.body) as BgmPagedUserEpisodesRaw;
      const eps: EpisodeItem[] = [];
      if (parsed.data !== undefined && Array.isArray(parsed.data)) {
        for (let i: number = 0; i < parsed.data.length; i++) {
          const entry = parsed.data[i];
          if (entry.episode !== undefined) {
            eps.push(BangumiRepository.mapEpisode(entry.episode, entry.type ?? 0));
          }
        }
      }
      return new RepoResponse<EpisodeItem[]>(true, eps);
    } catch (e) {
      return new RepoResponse<EpisodeItem[]>(false, [], '解析章节进度失败');
    }
  }

  static async updateUserEpisodeStatus(
    episodeId: number,
    epStatus: number,
    token: string
  ): Promise<RepoResponse<boolean>> {
    const url: string = `${ApiConstants.API_BASE}/v0/users/-/collections/-/episodes/${episodeId}`;
    const payload: BgmEpisodeUpdatePayload = { type: epStatus };
    const res: HttpResult = await HttpClient.putJson(url, JSON.stringify(payload), token);
    return new RepoResponse<boolean>(res.ok, res.ok, res.errorMessage);
  }

  static async batchUpdateUserEpisodes(
    subjectId: number,
    episodeIds: number[],
    epStatus: number,
    token: string
  ): Promise<RepoResponse<boolean>> {
    const url: string = `${ApiConstants.API_BASE}/v0/users/-/collections/${subjectId}/episodes`;
    const payload: BgmBatchEpisodeUpdatePayload = {
      episode_id: episodeIds,
      type: epStatus
    };
    const res: HttpResult = await HttpClient.patchJson(url, JSON.stringify(payload), token);
    if (res.ok) {
      return new RepoResponse<boolean>(true, true, '');
    }
    let allOk: boolean = true;
    let lastErr: string = res.errorMessage;
    const cap: number = Math.min(episodeIds.length, 24);
    for (let i: number = 0; i < cap; i++) {
      const putRes: RepoResponse<boolean> = await BangumiRepository.updateUserEpisodeStatus(episodeIds[i], epStatus, token);
      if (!putRes.ok) {
        allOk = false;
        lastErr = putRes.errorMessage;
      }
    }
    return new RepoResponse<boolean>(allOk, allOk, lastErr);
  }

  static async fetchSubjectCharacters(subjectId: number): Promise<RepoResponse<CharacterItem[]>> {
    const res: HttpResult = await HttpClient.getJson(`${ApiConstants.API_BASE}/v0/subjects/${subjectId}/characters`);
    if (!res.ok) {
      return new RepoResponse<CharacterItem[]>(false, [], res.errorMessage);
    }
    try {
      const rawList: BgmCharacterRaw[] = JSON.parse(res.body) as BgmCharacterRaw[];
      const items: CharacterItem[] = [];
      const maxLen: number = Math.min(rawList.length, 20);
      for (let i: number = 0; i < maxLen; i++) {
        const c: BgmCharacterRaw = rawList[i];
        const ci: CharacterItem = new CharacterItem();
        ci.id = c.id ?? 0;
        ci.name = c.name ?? '';
        ci.relation = c.relation ?? '';
        ci.avatarUrl = BangumiRepository.pickCover(c.images, false);
        items.push(ci);
      }
      return new RepoResponse<CharacterItem[]>(true, items);
    } catch (e) {
      return new RepoResponse<CharacterItem[]>(false, [], '解析角色数据失败');
    }
  }

  static async fetchCharacterDetail(characterId: number): Promise<RepoResponse<CharacterDetailData | null>> {
    const res: HttpResult = await HttpClient.getJson(`${ApiConstants.API_BASE}/v0/characters/${characterId}`);
    if (!res.ok) {
      return new RepoResponse<CharacterDetailData | null>(false, null, res.errorMessage);
    }
    try {
      const raw: BgmCharacterDetailRaw = JSON.parse(res.body) as BgmCharacterDetailRaw;
      const d: CharacterDetailData = new CharacterDetailData();
      d.id = raw.id ?? characterId;
      d.name = (raw.name ?? '').trim();
      d.summary = (raw.summary ?? '').trim();
      d.avatarUrl = BangumiRepository.pickCover(raw.images, true);
      d.gender = (raw.gender ?? '').trim();
      d.birthdayText = BangumiRepository.formatBirthday(raw.birth_year, raw.birth_mon, raw.birth_day);
      d.collectsCount = raw.stat?.collects ?? 0;
      d.commentsCount = raw.stat?.comments ?? 0;
      d.infobox = BangumiRepository.parseInfobox(raw.infobox);
      return new RepoResponse<CharacterDetailData | null>(true, d);
    } catch (e) {
      return new RepoResponse<CharacterDetailData | null>(false, null, '解析角色详情失败');
    }
  }

  static async fetchCharacterSubjects(characterId: number): Promise<RepoResponse<CharacterSubjectWork[]>> {
    const res: HttpResult = await HttpClient.getJson(`${ApiConstants.API_BASE}/v0/characters/${characterId}/subjects`);
    if (!res.ok) {
      return new RepoResponse<CharacterSubjectWork[]>(false, [], res.errorMessage);
    }
    try {
      const webBase: string = BangumiRepository.currentWebBase();
      const rawList: BgmCharacterSubjectRaw[] = JSON.parse(res.body) as BgmCharacterSubjectRaw[];
      const items: CharacterSubjectWork[] = [];
      const seen: Set<number> = new Set<number>();
      for (let i: number = 0; i < rawList.length && items.length < 30; i++) {
        const r: BgmCharacterSubjectRaw = rawList[i];
        const sid: number = r.id ?? 0;
        if (sid <= 0 || seen.has(sid)) {
          continue;
        }
        seen.add(sid);
        const w: CharacterSubjectWork = new CharacterSubjectWork();
        w.subjectId = sid;
        w.subjectType = r.type ?? 2;
        w.name = r.name ?? '';
        w.nameCn = r.name_cn ?? '';
        w.staffRole = (r.staff ?? '').trim();
        w.coverUrl = HtmlParser.normalizeImageUrl(r.image ?? '', webBase);
        items.push(w);
      }
      return new RepoResponse<CharacterSubjectWork[]>(true, items);
    } catch (e) {
      return new RepoResponse<CharacterSubjectWork[]>(false, [], '解析出演作品失败');
    }
  }

  static async fetchCharacterPersons(characterId: number): Promise<RepoResponse<CharacterVoiceActor[]>> {
    const res: HttpResult = await HttpClient.getJson(`${ApiConstants.API_BASE}/v0/characters/${characterId}/persons`);
    if (!res.ok) {
      return new RepoResponse<CharacterVoiceActor[]>(false, [], res.errorMessage);
    }
    try {
      const rawList: BgmCharacterPersonRaw[] = JSON.parse(res.body) as BgmCharacterPersonRaw[];
      const items: CharacterVoiceActor[] = [];
      const seen: Set<string> = new Set<string>();
      for (let i: number = 0; i < rawList.length && items.length < 24; i++) {
        const r: BgmCharacterPersonRaw = rawList[i];
        const pid: number = r.id ?? 0;
        const sid: number = r.subject_id ?? 0;
        const key: string = `${pid}_${sid}`;
        if (pid <= 0 || seen.has(key)) {
          continue;
        }
        seen.add(key);
        const va: CharacterVoiceActor = new CharacterVoiceActor();
        va.personId = pid;
        va.name = (r.name ?? '').trim();
        va.avatarUrl = BangumiRepository.pickCover(r.images, false);
        va.subjectId = sid;
        va.subjectTitle = (r.subject_name_cn ?? '').trim().length > 0
          ? (r.subject_name_cn ?? '').trim()
          : (r.subject_name ?? '').trim();
        va.roleText = (r.staff ?? 'CV').trim();
        items.push(va);
      }
      return new RepoResponse<CharacterVoiceActor[]>(true, items);
    } catch (e) {
      return new RepoResponse<CharacterVoiceActor[]>(false, [], '解析配音演员失败');
    }
  }

  static async fetchPersonDetail(personId: number): Promise<RepoResponse<PersonDetailData | null>> {
    const res: HttpResult = await HttpClient.getJson(`${ApiConstants.API_BASE}/v0/persons/${personId}`);
    if (!res.ok) {
      return new RepoResponse<PersonDetailData | null>(false, null, res.errorMessage);
    }
    try {
      const raw: BgmPersonDetailRaw = JSON.parse(res.body) as BgmPersonDetailRaw;
      const d: PersonDetailData = new PersonDetailData();
      d.id = raw.id ?? personId;
      d.name = (raw.name ?? '').trim();
      d.summary = (raw.summary ?? '').trim();
      d.avatarUrl = BangumiRepository.pickCover(raw.images, true);
      d.careers = Array.isArray(raw.career) ? raw.career : [];
      d.gender = (raw.gender ?? '').trim();
      d.birthdayText = BangumiRepository.formatBirthday(raw.birth_year, raw.birth_mon, raw.birth_day);
      d.collectsCount = raw.stat?.collects ?? 0;
      d.commentsCount = raw.stat?.comments ?? 0;
      d.infobox = BangumiRepository.parseInfobox(raw.infobox);
      return new RepoResponse<PersonDetailData | null>(true, d);
    } catch (e) {
      return new RepoResponse<PersonDetailData | null>(false, null, '解析人物详情失败');
    }
  }

  static async fetchPersonSubjects(personId: number): Promise<RepoResponse<PersonSubjectWork[]>> {
    const res: HttpResult = await HttpClient.getJson(`${ApiConstants.API_BASE}/v0/persons/${personId}/subjects`);
    if (!res.ok) {
      return new RepoResponse<PersonSubjectWork[]>(false, [], res.errorMessage);
    }
    try {
      const webBase: string = BangumiRepository.currentWebBase();
      const rawList: BgmPersonSubjectRaw[] = JSON.parse(res.body) as BgmPersonSubjectRaw[];
      const items: PersonSubjectWork[] = [];
      const seen: Set<string> = new Set<string>();
      for (let i: number = 0; i < rawList.length && items.length < 36; i++) {
        const r: BgmPersonSubjectRaw = rawList[i];
        const sid: number = r.id ?? 0;
        const role: string = (r.staff ?? '').trim();
        const key: string = `${sid}_${role}`;
        if (sid <= 0 || seen.has(key)) {
          continue;
        }
        seen.add(key);
        const w: PersonSubjectWork = new PersonSubjectWork();
        w.subjectId = sid;
        w.subjectType = r.type ?? 2;
        w.name = r.name ?? '';
        w.nameCn = r.name_cn ?? '';
        w.staffRole = role;
        w.coverUrl = HtmlParser.normalizeImageUrl(r.image ?? '', webBase);
        items.push(w);
      }
      return new RepoResponse<PersonSubjectWork[]>(true, items);
    } catch (e) {
      return new RepoResponse<PersonSubjectWork[]>(false, [], '解析参与作品失败');
    }
  }

  static async fetchPersonCharacters(personId: number): Promise<RepoResponse<PersonVoicedCharacter[]>> {
    const res: HttpResult = await HttpClient.getJson(`${ApiConstants.API_BASE}/v0/persons/${personId}/characters`);
    if (!res.ok) {
      return new RepoResponse<PersonVoicedCharacter[]>(false, [], res.errorMessage);
    }
    try {
      const rawList: BgmPersonCharacterRaw[] = JSON.parse(res.body) as BgmPersonCharacterRaw[];
      const items: PersonVoicedCharacter[] = [];
      const seen: Set<string> = new Set<string>();
      for (let i: number = 0; i < rawList.length && items.length < 30; i++) {
        const r: BgmPersonCharacterRaw = rawList[i];
        const cid: number = r.id ?? 0;
        const sid: number = r.subject_id ?? 0;
        const key: string = `${cid}_${sid}`;
        if (cid <= 0 || seen.has(key)) {
          continue;
        }
        seen.add(key);
        const ch: PersonVoicedCharacter = new PersonVoicedCharacter();
        ch.characterId = cid;
        ch.name = (r.name ?? '').trim();
        ch.avatarUrl = BangumiRepository.pickCover(r.images, false);
        ch.subjectId = sid;
        ch.subjectTitle = (r.subject_name_cn ?? '').trim().length > 0
          ? (r.subject_name_cn ?? '').trim()
          : (r.subject_name ?? '').trim();
        ch.roleText = (r.staff ?? '').trim();
        items.push(ch);
      }
      return new RepoResponse<PersonVoicedCharacter[]>(true, items);
    } catch (e) {
      return new RepoResponse<PersonVoicedCharacter[]>(false, [], '解析配音角色失败');
    }
  }

  private static staffPriority(relation: string): number {
    if (relation === '原作') {
      return 1;
    }
    if (relation === '导演' || relation === '总导演' || relation === '监督') {
      return 2;
    }
    if (relation === '动画制作' || relation === '制作') {
      return 3;
    }
    if (relation === '系列构成') {
      return 4;
    }
    if (relation === '人物设定') {
      return 5;
    }
    if (relation === '音乐') {
      return 6;
    }
    if (relation === '总作画监督' || relation === '作画监督') {
      return 7;
    }
    if (relation === '脚本') {
      return 8;
    }
    if (relation === '美术监督' || relation === '摄影监督' || relation === '音响监督') {
      return 9;
    }
    return 20;
  }

  static async fetchSubjectPersons(subjectId: number): Promise<RepoResponse<StaffItem[]>> {
    const res: HttpResult = await HttpClient.getJson(`${ApiConstants.API_BASE}/v0/subjects/${subjectId}/persons`);
    if (!res.ok) {
      return new RepoResponse<StaffItem[]>(false, [], res.errorMessage);
    }
    try {
      const rawList: BgmPersonRaw[] = JSON.parse(res.body) as BgmPersonRaw[];
      const all: StaffItem[] = [];
      const seenKeys: Set<string> = new Set<string>();
      for (let i: number = 0; i < rawList.length; i++) {
        const p: BgmPersonRaw = rawList[i];
        const name: string = (p.name ?? '').trim();
        const relation: string = (p.relation ?? '').trim();
        if (name.length === 0) {
          continue;
        }
        const dedupKey: string = `${p.id ?? 0}_${relation}`;
        if (seenKeys.has(dedupKey)) {
          continue;
        }
        seenKeys.add(dedupKey);
        const si: StaffItem = new StaffItem();
        si.id = p.id ?? 0;
        si.name = name;
        si.relation = relation;
        si.eps = (p.eps ?? '').trim();
        si.avatarUrl = BangumiRepository.pickCover(p.images, false);
        all.push(si);
      }
      all.sort((a: StaffItem, b: StaffItem) => {
        const pa: number = BangumiRepository.staffPriority(a.relation);
        const pb: number = BangumiRepository.staffPriority(b.relation);
        return pa - pb;
      });
      return new RepoResponse<StaffItem[]>(true, all.slice(0, 24));
    } catch (e) {
      return new RepoResponse<StaffItem[]>(false, [], '解析制作人员失败');
    }
  }

  static async fetchSubjectComments(subjectId: number): Promise<RepoResponse<SubjectCommentItem[]>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const url: string = `${webBase}/subject/${subjectId}/comments`;
    const res: HttpResult = await HttpClient.getHtml(url);
    if (!res.ok) {
      return new RepoResponse<SubjectCommentItem[]>(false, [], res.errorMessage);
    }
    const items: SubjectCommentItem[] = HtmlParser.parseSubjectComments(res.body, webBase);
    return new RepoResponse<SubjectCommentItem[]>(true, items);
  }

  static async fetchSubjectBoard(subjectId: number): Promise<RepoResponse<SubjectBoardData>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const url: string = `${webBase}/subject/${subjectId}`;
    const res: HttpResult = await HttpClient.getHtml(url);
    if (!res.ok) {
      return new RepoResponse<SubjectBoardData>(false, new SubjectBoardData(), res.errorMessage);
    }
    const board: SubjectBoardData = new SubjectBoardData();
    board.blogs = HtmlParser.parseSubjectBlogs(res.body, webBase, 15);
    board.topics = HtmlParser.parseSubjectTopics(res.body, webBase, 20);
    return new RepoResponse<SubjectBoardData>(true, board);
  }

  static async fetchSubjectReviews(
    subjectId: number,
    page: number = 1
  ): Promise<RepoResponse<SubjectReviewsPageData>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const safePage: number = page < 1 ? 1 : page;
    const url: string = `${webBase}/subject/${subjectId}/reviews?page=${safePage}`;
    const res: HttpResult = await HttpClient.getHtml(url);
    const out: SubjectReviewsPageData = new SubjectReviewsPageData();
    out.currentPage = safePage;
    out.totalPages = safePage;
    if (!res.ok) {
      return new RepoResponse<SubjectReviewsPageData>(false, out, res.errorMessage);
    }
    const items: ChannelBlogItem[] = HtmlParser.parseBlogList(res.body, webBase, 40);
    const pager: PaginationInfo = HtmlParser.parsePaginationInfo(res.body);
    out.items = items;
    out.currentPage = pager.currentPage >= safePage ? pager.currentPage : safePage;
    out.totalPages = pager.totalPages >= out.currentPage ? pager.totalPages : out.currentPage;
    // Live edge case: Bangumi can report (1/30) while the final page returns 0 entries.
    out.hasMore = items.length > 0 && pager.hasMore && out.currentPage < out.totalPages;
    return new RepoResponse<SubjectReviewsPageData>(true, out);
  }

  static async fetchSubjectBoardTopicsFull(subjectId: number): Promise<RepoResponse<SubjectTopicItem[]>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const url: string = `${webBase}/subject/${subjectId}/board`;
    const res: HttpResult = await HttpClient.getHtml(url);
    if (!res.ok) {
      return new RepoResponse<SubjectTopicItem[]>(false, [], res.errorMessage);
    }
    const items: SubjectTopicItem[] = HtmlParser.parseSubjectTopics(res.body, webBase, 0);
    return new RepoResponse<SubjectTopicItem[]>(true, items);
  }

  static async fetchAnitabiLandmarks(subjectId: number): Promise<RepoResponse<AnitabiSubjectData>> {
    const out: AnitabiSubjectData = new AnitabiSubjectData();
    out.subjectId = subjectId;
    out.mapUrl = `https://www.anitabi.cn/map?bangumiId=${subjectId}`;
    const url: string = `https://api.anitabi.cn/bangumi/${subjectId}/lite`;
    const res: HttpResult = await HttpClient.getJson(url);
    if (!res.ok) {
      return new RepoResponse<AnitabiSubjectData>(false, out, res.errorMessage);
    }
    try {
      const raw: AnitabiSubjectRaw = JSON.parse(res.body) as AnitabiSubjectRaw;
      out.city = (raw.city ?? '').trim();
      out.pointsLength = raw.pointsLength ?? 0;
      out.imagesLength = raw.imagesLength ?? 0;
      if (raw.litePoints !== undefined && Array.isArray(raw.litePoints)) {
        const pts: AnitabiPointItem[] = [];
        for (let i: number = 0; i < raw.litePoints.length && pts.length < 12; i++) {
          const p: AnitabiPointRaw = raw.litePoints[i];
          const item: AnitabiPointItem = new AnitabiPointItem();
          item.id = (p.id ?? `pt_${i}`).trim();
          item.cn = (p.cn ?? '').trim();
          item.name = (p.name ?? '').trim();
          item.imageUrl = (p.image ?? '').trim();
          item.ep = p.ep ?? 0;
          item.seconds = p.s ?? 0;
          if (p.geo !== undefined && Array.isArray(p.geo) && p.geo.length >= 2) {
            item.lat = p.geo[0] ?? 0;
            item.lng = p.geo[1] ?? 0;
          }
          item.origin = (p.origin ?? '').trim();
          item.originUrl = (p.originURL ?? '').trim().length > 0
            ? (p.originURL ?? '').trim()
            : out.mapUrl;
          if (item.displayName().length > 0 || item.imageUrl.length > 0) {
            pts.push(item);
          }
        }
        out.points = pts;
        if (out.pointsLength <= 0) {
          out.pointsLength = pts.length;
        }
      }
      return new RepoResponse<AnitabiSubjectData>(true, out);
    } catch (e) {
      return new RepoResponse<AnitabiSubjectData>(false, out, '解析取景地标数据失败');
    }
  }

  static async fetchSubjectRelations(subjectId: number): Promise<RepoResponse<RelatedSubjectItem[]>> {
    const res: HttpResult = await HttpClient.getJson(`${ApiConstants.API_BASE}/v0/subjects/${subjectId}/subjects`);
    if (!res.ok) {
      return new RepoResponse<RelatedSubjectItem[]>(false, [], res.errorMessage);
    }
    try {
      const rawList: BgmRelatedSubjectRaw[] = JSON.parse(res.body) as BgmRelatedSubjectRaw[];
      const items: RelatedSubjectItem[] = [];
      const maxLen: number = Math.min(rawList.length, 16);
      for (let i: number = 0; i < maxLen; i++) {
        const r: BgmRelatedSubjectRaw = rawList[i];
        const ri: RelatedSubjectItem = new RelatedSubjectItem();
        ri.id = r.id ?? 0;
        ri.subjectType = r.type ?? 2;
        ri.name = r.name ?? '';
        ri.nameCn = r.name_cn ?? '';
        ri.relation = r.relation ?? '';
        ri.coverUrl = BangumiRepository.pickCover(r.images, false);
        items.push(ri);
      }
      return new RepoResponse<RelatedSubjectItem[]>(true, items);
    } catch (e) {
      return new RepoResponse<RelatedSubjectItem[]>(false, [], '解析关联条目失败');
    }
  }

  static async fetchMe(token: string): Promise<RepoResponse<UserProfile | null>> {
    const res: HttpResult = await HttpClient.getJson(`${ApiConstants.API_BASE}/v0/me`, token);
    if (!res.ok) {
      return new RepoResponse<UserProfile | null>(false, null, res.errorMessage);
    }
    try {
      const raw: BgmUserRaw = JSON.parse(res.body) as BgmUserRaw;
      return new RepoResponse<UserProfile | null>(true, BangumiRepository.mapUser(raw));
    } catch (e) {
      return new RepoResponse<UserProfile | null>(false, null, '解析用户信息失败');
    }
  }

  static async fetchUserCollections(
    username: string,
    subjectType: number,
    collectionType: number,
    token: string,
    limit: number = 30,
    offset: number = 0
  ): Promise<RepoResponse<PagedResult<UserCollectionItem>>> {
    let url: string = `${ApiConstants.API_BASE}/v0/users/${encodeURIComponent(username)}/collections?limit=${limit}&offset=${offset}`;
    if (subjectType > 0) {
      url += `&subject_type=${subjectType}`;
    }
    if (collectionType > 0) {
      url += `&type=${collectionType}`;
    }
    const res: HttpResult = await HttpClient.getJson(url, token);
    if (!res.ok) {
      return new RepoResponse<PagedResult<UserCollectionItem>>(false, new PagedResult<UserCollectionItem>(0, []), res.errorMessage);
    }
    try {
      const parsed: BgmPagedUserCollectionsRaw = JSON.parse(res.body) as BgmPagedUserCollectionsRaw;
      const items: UserCollectionItem[] = [];
      if (parsed.data !== undefined && Array.isArray(parsed.data)) {
        for (let i: number = 0; i < parsed.data.length; i++) {
          items.push(BangumiRepository.mapUserCollection(parsed.data[i]));
        }
      }
      return new RepoResponse<PagedResult<UserCollectionItem>>(
        true,
        new PagedResult<UserCollectionItem>(parsed.total ?? items.length, items)
      );
    } catch (e) {
      return new RepoResponse<PagedResult<UserCollectionItem>>(false, new PagedResult<UserCollectionItem>(0, []), '解析用户收藏失败');
    }
  }

  static async fetchUserSubjectCollection(
    username: string,
    subjectId: number,
    token: string
  ): Promise<RepoResponse<UserCollectionItem | null>> {
    const url: string = `${ApiConstants.API_BASE}/v0/users/${encodeURIComponent(username)}/collections/${subjectId}`;
    const res: HttpResult = await HttpClient.getJson(url, token);
    if (!res.ok) {
      if (res.statusCode === 404) {
        return new RepoResponse<UserCollectionItem | null>(true, null, '');
      }
      return new RepoResponse<UserCollectionItem | null>(false, null, res.errorMessage);
    }
    try {
      const raw: BgmUserCollectionRaw = JSON.parse(res.body) as BgmUserCollectionRaw;
      return new RepoResponse<UserCollectionItem | null>(true, BangumiRepository.mapUserCollection(raw));
    } catch (e) {
      return new RepoResponse<UserCollectionItem | null>(false, null, '解析条目收藏状态失败');
    }
  }

  static async updateUserSubjectCollection(
    subjectId: number,
    collectionType: number,
    rate: number,
    comment: string,
    token: string
  ): Promise<RepoResponse<boolean>> {
    const url: string = `${ApiConstants.API_BASE}/v0/users/-/collections/${subjectId}`;
    const payload: BgmCollectionUpdatePayload = {
      type: collectionType
    };
    if (rate >= 0 && rate <= 10) {
      payload.rate = rate;
    }
    payload.comment = comment.trim();
    const res: HttpResult = await HttpClient.postJson(url, JSON.stringify(payload), token);
    return new RepoResponse<boolean>(res.ok, res.ok, res.errorMessage);
  }

  static async fetchRakuenTopics(category: string = 'all'): Promise<RepoResponse<RakuenTopicItem[]>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const query: string = category === 'all' ? '' : `?type=${encodeURIComponent(category)}`;
    const url: string = `${webBase}/rakuen/topiclist${query}`;
    const res: HttpResult = await HttpClient.getHtml(url);
    if (!res.ok) {
      return new RepoResponse<RakuenTopicItem[]>(false, [], res.errorMessage);
    }
    const items: RakuenTopicItem[] = HtmlParser.parseRakuenTopics(res.body, webBase);
    return new RepoResponse<RakuenTopicItem[]>(true, items);
  }

  static async fetchTopicDetail(topicType: string, topicId: string): Promise<RepoResponse<TopicDetailData | null>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const url: string = `${webBase}/rakuen/topic/${encodeURIComponent(topicType)}/${encodeURIComponent(topicId)}`;
    const res: HttpResult = await HttpClient.getHtml(url);
    if (!res.ok) {
      return new RepoResponse<TopicDetailData | null>(false, null, res.errorMessage);
    }
    const detail: TopicDetailData = HtmlParser.parseTopicDetail(res.body, topicId, topicType, webBase);
    return new RepoResponse<TopicDetailData | null>(true, detail);
  }

  static async fetchTimeline(
    category: string = 'all',
    scope: CapsuleScope = 'all',
    page: number = 1,
    webCookie: string = '',
    selfUsername: string = '',
    actor?: TimelineActorHint
  ): Promise<RepoResponse<TimelinePageData>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const normCat: string = normalizeCapsuleCategory(category);
    const safePage: number = page < 1 ? 1 : page;
    const params: string[] = [];
    if (normCat !== 'all') {
      params.push(`type=${encodeURIComponent(normCat)}`);
    }
    if (safePage > 1) {
      params.push(`page=${safePage}`);
      params.push('ajax=1');
    }
    const querySuffix: string = params.length > 0 ? `?${params.join('&')}` : '';

    if (scope === 'friends') {
      if (webCookie.trim().length === 0) {
        return new RepoResponse<TimelinePageData>(false, new TimelinePageData(), '请先登录网页版后再查看好友动态', 401);
      }
      const url: string = `${webBase}/timeline${querySuffix}`;
      const res: HttpResult = await HttpClient.getHtml(url, webCookie);
      if (!res.ok) {
        return new RepoResponse<TimelinePageData>(false, new TimelinePageData(), res.errorMessage, res.statusCode);
      }
      if (HtmlParser.isGuestTimelineHtml(res.body)) {
        return new RepoResponse<TimelinePageData>(false, new TimelinePageData(), '网页登录态已失效，请重新同步 Cookie', 401);
      }
      const data: TimelinePageData = HtmlParser.parseTimelinePage(res.body, webBase, false);
      // Guard mid-session cookie expiry on ajax=1 page>1: Bangumi returns global items with empty #tmlPager (no prev link).
      if (safePage > 1 && data.items.length > 0 && res.body.includes('id="tmlPager"') &&
        !res.body.includes('上一页') && !res.body.includes(`page=${safePage - 1}`) && !res.body.includes('page=1')) {
        return new RepoResponse<TimelinePageData>(false, new TimelinePageData(), '网页登录态已失效，请重新同步 Cookie', 401);
      }
      if (safePage > data.currentPage) {
        data.currentPage = safePage;
      }
      if (data.totalPages < data.currentPage) {
        data.totalPages = data.currentPage;
      }
      if (data.items.length === 0) {
        data.hasMore = false;
      }
      return new RepoResponse<TimelinePageData>(true, data, '', res.statusCode);
    }

    if (scope === 'self') {
      const handle: string = selfUsername.trim();
      if (handle.length === 0) {
        return new RepoResponse<TimelinePageData>(
          false,
          new TimelinePageData(),
          '请先使用 Access Token 登录以查看个人时间胶囊',
          401
        );
      }
      const url: string = `${webBase}/user/${encodeURIComponent(handle)}/timeline${querySuffix}`;
      const effectiveCookie: string = webCookie.trim().length > 0 ? webCookie : '';
      const res: HttpResult = await HttpClient.getHtml(url, effectiveCookie);
      if (!res.ok) {
        return new RepoResponse<TimelinePageData>(false, new TimelinePageData(), res.errorMessage, res.statusCode);
      }
      if (HtmlParser.isUserNotFoundHtml(res.body)) {
        return new RepoResponse<TimelinePageData>(false, new TimelinePageData(), '未找到对应的 Bangumi 用户动态', 404);
      }
      const effectiveActor: TimelineActorHint = {
        id: (actor?.id ?? '').trim().length > 0 ? (actor?.id ?? '').trim() : handle,
        name: (actor?.name ?? '').trim(),
        avatar: (actor?.avatar ?? '').trim()
      };
      const data: TimelinePageData = HtmlParser.parseTimelinePage(res.body, webBase, true, effectiveActor);
      if (safePage > data.currentPage) {
        data.currentPage = safePage;
      }
      if (data.totalPages < data.currentPage) {
        data.totalPages = data.currentPage;
      }
      if (data.items.length === 0) {
        data.hasMore = false;
      }
      return new RepoResponse<TimelinePageData>(true, data, '', res.statusCode);
    }

    // Strictly omit cookies for global ('all') scope so logged-in users still see public timeline.
    const url: string = `${webBase}/timeline${querySuffix}`;
    const res: HttpResult = await HttpClient.getHtml(url, '');
    if (!res.ok) {
      return new RepoResponse<TimelinePageData>(false, new TimelinePageData(), res.errorMessage, res.statusCode);
    }
    const data: TimelinePageData = HtmlParser.parseTimelinePage(res.body, webBase, false);
    if (safePage > data.currentPage) {
      data.currentPage = safePage;
    }
    if (data.totalPages < data.currentPage) {
      data.totalPages = data.currentPage;
    }
    data.hasMore = false;
    return new RepoResponse<TimelinePageData>(true, data, '', res.statusCode);
  }

  static async fetchPublicTimeline(category: string = 'all'): Promise<RepoResponse<TimelineEventItem[]>> {
    const res: RepoResponse<TimelinePageData> = await BangumiRepository.fetchTimeline(category, 'all', 1, '', '');
    return new RepoResponse<TimelineEventItem[]>(res.ok, res.data.items, res.errorMessage, res.statusCode);
  }

  static async fetchChannelFeatured(slug: string, cookie: string = ''): Promise<RepoResponse<ChannelFeaturedItem[]>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const url: string = `${webBase}/${encodeURIComponent(slug)}`;
    const res: HttpResult = await HttpClient.getHtml(url, cookie);
    if (!res.ok) {
      return new RepoResponse<ChannelFeaturedItem[]>(false, [], res.errorMessage);
    }
    const items: ChannelFeaturedItem[] = HtmlParser.parseChannelFeatured(res.body, slug, webBase);
    return new RepoResponse<ChannelFeaturedItem[]>(true, items);
  }

  static async fetchChannelPage(
    slug: string,
    cookie: string = '',
    fallbackToPublic: boolean = true
  ): Promise<RepoResponse<ChannelPageData>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const url: string = `${webBase}/${encodeURIComponent(slug)}`;
    const res: HttpResult = await HttpClient.getHtml(url, cookie);
    if (!res.ok) {
      return new RepoResponse<ChannelPageData>(false, new ChannelPageData(), res.errorMessage);
    }
    const data: ChannelPageData = HtmlParser.parseChannelPage(res.body, slug, webBase);
    if (data.friends.length === 0 && fallbackToPublic) {
      const pubRes: RepoResponse<TimelineEventItem[]> = await BangumiRepository.fetchPublicTimeline('subject');
      if (pubRes.ok && pubRes.data.length > 0) {
        const fallbackFriends: ChannelFriendActivityItem[] = [];
        for (let i: number = 0; i < pubRes.data.length && fallbackFriends.length < 14; i++) {
          const ev: TimelineEventItem = pubRes.data[i];
          if (ev.subjectId > 0) {
            const f: ChannelFriendActivityItem = new ChannelFriendActivityItem();
            f.subjectId = ev.subjectId;
            f.subjectName = ev.subjectTitle;
            f.coverUrl = ev.subjectCover;
            f.userId = ev.id;
            f.userName = ev.userName;
            f.actionText = ev.actionText.length > 0 ? ev.actionText : '近期动态';
            f.isFallbackPublic = true;
            fallbackFriends.push(f);
          }
        }
        if (fallbackFriends.length > 0) {
          data.friends = fallbackFriends;
          data.friendsFromFallback = true;
        }
      }
    }
    return new RepoResponse<ChannelPageData>(true, data);
  }

  static async fetchNewSeasonSubjects(
    year: number,
    month: number,
    subjectType: number = 2,
    sort: string = 'heat',
    limit: number = 20,
    offset: number = 0
  ): Promise<RepoResponse<PagedResult<SubjectItem>>> {
    const settings: AppSettings = BangumiRepository.currentSettings();
    const startMonthStr: string = `${month}`.padStart(2, '0');
    const nextYear: number = month >= 10 ? year + 1 : year;
    const nextMonth: number = month >= 10 ? 1 : month + 3;
    const endMonthStr: string = `${nextMonth}`.padStart(2, '0');
    const filterObj: BgmSearchFilterPayload = {
      type: [subjectType],
      air_date: [`>=${year}-${startMonthStr}-01`, `<${nextYear}-${endMonthStr}-01`]
    };
    if (settings.filterNsfw) {
      filterObj.nsfw = false;
    }
    const payload: BgmSearchPayload = {
      keyword: '',
      sort: sort,
      filter: filterObj
    };
    const url: string = `${ApiConstants.API_BASE}/v0/search/subjects?limit=${limit}&offset=${offset}`;
    const res: HttpResult = await HttpClient.postJson(url, JSON.stringify(payload));
    if (!res.ok) {
      return new RepoResponse<PagedResult<SubjectItem>>(false, new PagedResult<SubjectItem>(0, []), res.errorMessage);
    }
    try {
      const parsed: BgmPagedSubjectsRaw = JSON.parse(res.body) as BgmPagedSubjectsRaw;
      const items: SubjectItem[] = [];
      if (parsed.data !== undefined && Array.isArray(parsed.data)) {
        for (let i: number = 0; i < parsed.data.length; i++) {
          const subj: SubjectItem = BangumiRepository.mapSubject(parsed.data[i]);
          if (!settings.filterNsfw || !subj.nsfw) {
            items.push(subj);
          }
        }
      }
      return new RepoResponse<PagedResult<SubjectItem>>(true, new PagedResult<SubjectItem>(parsed.total ?? items.length, items));
    } catch (e) {
      return new RepoResponse<PagedResult<SubjectItem>>(false, new PagedResult<SubjectItem>(0, []), '解析新番数据失败');
    }
  }

  static async fetchSubjectsByTag(
    subjectType: number,
    tagName: string,
    sort: string = 'rank',
    limit: number = 20,
    offset: number = 0
  ): Promise<RepoResponse<PagedResult<SubjectItem>>> {
    const settings: AppSettings = BangumiRepository.currentSettings();
    const filterObj: BgmSearchFilterPayload = {
      type: [subjectType],
      tag: [tagName.trim()]
    };
    if (settings.filterNsfw) {
      filterObj.nsfw = false;
    }
    const payload: BgmSearchPayload = {
      keyword: '',
      sort: sort,
      filter: filterObj
    };
    const url: string = `${ApiConstants.API_BASE}/v0/search/subjects?limit=${limit}&offset=${offset}`;
    const res: HttpResult = await HttpClient.postJson(url, JSON.stringify(payload));
    if (!res.ok) {
      return new RepoResponse<PagedResult<SubjectItem>>(false, new PagedResult<SubjectItem>(0, []), res.errorMessage);
    }
    try {
      const parsed: BgmPagedSubjectsRaw = JSON.parse(res.body) as BgmPagedSubjectsRaw;
      const items: SubjectItem[] = [];
      if (parsed.data !== undefined && Array.isArray(parsed.data)) {
        for (let i: number = 0; i < parsed.data.length; i++) {
          const subj: SubjectItem = BangumiRepository.mapSubject(parsed.data[i]);
          if (!settings.filterNsfw || !subj.nsfw) {
            items.push(subj);
          }
        }
      }
      return new RepoResponse<PagedResult<SubjectItem>>(true, new PagedResult<SubjectItem>(parsed.total ?? items.length, items));
    } catch (e) {
      return new RepoResponse<PagedResult<SubjectItem>>(false, new PagedResult<SubjectItem>(0, []), '解析标签条目失败');
    }
  }

  static async fetchCatalogList(orderBy: string = 'collect'): Promise<RepoResponse<CatalogItem[]>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const query: string = orderBy === 'collect' ? '?orderby=collect' : '';
    const url: string = `${webBase}/index/browser${query}`;
    const res: HttpResult = await HttpClient.getHtml(url);
    if (!res.ok) {
      return new RepoResponse<CatalogItem[]>(false, [], res.errorMessage);
    }
    return new RepoResponse<CatalogItem[]>(true, HtmlParser.parseCatalogList(res.body, webBase));
  }

  static async fetchBlogList(channelSlug: string = 'anime'): Promise<RepoResponse<ChannelBlogItem[]>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const url: string = `${webBase}/${encodeURIComponent(channelSlug)}/blog`;
    const res: HttpResult = await HttpClient.getHtml(url);
    if (!res.ok) {
      return new RepoResponse<ChannelBlogItem[]>(false, [], res.errorMessage);
    }
    return new RepoResponse<ChannelBlogItem[]>(true, HtmlParser.parseBlogList(res.body, webBase, 30));
  }

  static async fetchGroupList(): Promise<RepoResponse<GroupItem[]>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const url: string = `${webBase}/group/discover`;
    const res: HttpResult = await HttpClient.getHtml(url);
    if (!res.ok) {
      return new RepoResponse<GroupItem[]>(false, [], res.errorMessage);
    }
    return new RepoResponse<GroupItem[]>(true, HtmlParser.parseGroupList(res.body, webBase));
  }

  static async fetchTagCloud(channelSlug: string = 'anime'): Promise<RepoResponse<ChannelTagItem[]>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const url: string = `${webBase}/${encodeURIComponent(channelSlug)}/tag`;
    const res: HttpResult = await HttpClient.getHtml(url);
    if (!res.ok) {
      return new RepoResponse<ChannelTagItem[]>(false, [], res.errorMessage);
    }
    return new RepoResponse<ChannelTagItem[]>(true, HtmlParser.parseTagCloud(res.body, 120));
  }

  static async fetchYearbook(year: number): Promise<RepoResponse<YearbookSection[]>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const url: string = `${webBase}/award/${year}`;
    const res: HttpResult = await HttpClient.getHtml(url);
    if (!res.ok) {
      return new RepoResponse<YearbookSection[]>(false, [], res.errorMessage);
    }
    const sections: YearbookSection[] = HtmlParser.parseYearbook(res.body, webBase);
    if (sections.length > 0) {
      ResponseCacheStore.setText(`yearbook_${year}`, JSON.stringify(sections));
    }
    return new RepoResponse<YearbookSection[]>(true, sections);
  }

  static loadCachedJson<T>(cacheKey: string): T | null {
    const raw: string = ResponseCacheStore.getText(cacheKey);
    if (raw.length === 0) {
      return null;
    }
    try {
      return JSON.parse(raw) as T;
    } catch (e) {
      return null;
    }
  }

  static saveCachedJson<T>(cacheKey: string, value: T): void {
    try {
      ResponseCacheStore.setText(cacheKey, JSON.stringify(value));
    } catch (e) {
      // Ignore serialization failure
    }
  }

  static loadCachedSubjects(cacheKey: string): SubjectItem[] {
    const raw: SubjectItem[] | null = BangumiRepository.loadCachedJson<SubjectItem[]>(cacheKey);
    if (raw === null || !Array.isArray(raw)) {
      return [];
    }
    const out: SubjectItem[] = [];
    for (let i: number = 0; i < raw.length; i++) {
      const r: SubjectItem = raw[i];
      const s: SubjectItem = new SubjectItem();
      s.id = r.id ?? 0;
      s.subjectType = r.subjectType ?? 2;
      s.name = r.name ?? '';
      s.nameCn = r.nameCn ?? '';
      s.summary = r.summary ?? '';
      s.airDate = r.airDate ?? '';
      s.airWeekday = r.airWeekday ?? 0;
      s.platform = r.platform ?? '';
      s.coverUrl = r.coverUrl ?? '';
      s.coverLargeUrl = r.coverLargeUrl ?? '';
      s.score = r.score ?? 0;
      s.ratingTotal = r.ratingTotal ?? 0;
      s.rank = r.rank ?? 0;
      s.totalEpisodes = r.totalEpisodes ?? 0;
      s.doingCount = r.doingCount ?? 0;
      if (s.id > 0) {
        out.push(s);
      }
    }
    return out;
  }

  static async fetchCatalogDetail(catalogId: string): Promise<RepoResponse<CatalogDetailData | null>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const metaUrl: string = `${ApiConstants.API_BASE}/v0/indices/${encodeURIComponent(catalogId)}`;
    const subjUrl: string = `${ApiConstants.API_BASE}/v0/indices/${encodeURIComponent(catalogId)}/subjects?limit=40&offset=0`;
    const results: [HttpResult, HttpResult] = await Promise.all([
      HttpClient.getJson(metaUrl),
      HttpClient.getJson(subjUrl)
    ]);
    if (results[0].ok || results[1].ok) {
      const data: CatalogDetailData = new CatalogDetailData();
      data.id = catalogId;
      data.webUrl = `${webBase}/index/${catalogId}`;
      if (results[0].ok) {
        try {
          const meta: BgmIndexMetaRaw = JSON.parse(results[0].body) as BgmIndexMetaRaw;
          data.title = (meta.title ?? '').trim();
          data.description = (meta.desc ?? '').trim();
          data.totalCount = meta.total ?? 0;
          data.creatorName = meta.creator?.nickname ?? meta.creator?.username ?? '';
          data.creatorAvatar = HtmlParser.normalizeImageUrl(
            meta.creator?.avatar?.medium ?? meta.creator?.avatar?.small ?? '',
            webBase
          );
        } catch (e) {
          // Ignore meta parse error
        }
      }
      if (results[1].ok) {
        try {
          const paged: BgmPagedIndexSubjectsRaw = JSON.parse(results[1].body) as BgmPagedIndexSubjectsRaw;
          if (paged.total !== undefined && paged.total > data.totalCount) {
            data.totalCount = paged.total;
          }
          if (paged.data !== undefined && Array.isArray(paged.data)) {
            for (let i: number = 0; i < paged.data.length; i++) {
              const r = paged.data[i];
              const s: SubjectItem = new SubjectItem();
              s.id = r.id ?? 0;
              s.subjectType = r.type ?? 2;
              s.name = r.name ?? '';
              s.nameCn = r.name_cn ?? '';
              s.airDate = r.date ?? '';
              s.summary = (r.comment ?? '').trim();
              s.coverUrl = BangumiRepository.pickCover(r.images, false);
              if (s.id > 0) {
                data.subjects.push(s);
              }
            }
          }
        } catch (e) {
          // Ignore subjects parse error
        }
      }
      if (data.subjects.length > 0 || data.title.length > 0) {
        ResponseCacheStore.setText(`cat_detail_${catalogId}`, JSON.stringify(data));
        return new RepoResponse<CatalogDetailData | null>(true, data);
      }
    }
    const htmlRes: HttpResult = await HttpClient.getHtml(`${webBase}/index/${encodeURIComponent(catalogId)}`);
    if (!htmlRes.ok) {
      return new RepoResponse<CatalogDetailData | null>(false, null, htmlRes.errorMessage);
    }
    const parsed: CatalogDetailData = HtmlParser.parseCatalogDetail(htmlRes.body, catalogId, webBase);
    if (parsed.subjects.length > 0 || parsed.title.length > 0) {
      ResponseCacheStore.setText(`cat_detail_${catalogId}`, JSON.stringify(parsed));
    }
    return new RepoResponse<CatalogDetailData | null>(true, parsed);
  }

  static async fetchBlogDetail(blogId: string): Promise<RepoResponse<BlogDetailData | null>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const res: HttpResult = await HttpClient.getHtml(`${webBase}/blog/${encodeURIComponent(blogId)}`);
    if (!res.ok) {
      return new RepoResponse<BlogDetailData | null>(false, null, res.errorMessage);
    }
    const detail: BlogDetailData = HtmlParser.parseBlogDetail(res.body, blogId, webBase);
    if (detail.content.length > 0 || detail.title.length > 0) {
      ResponseCacheStore.setText(`blog_detail_${blogId}`, JSON.stringify(detail));
    }
    return new RepoResponse<BlogDetailData | null>(true, detail);
  }

  static async fetchGroupDetail(groupSlug: string): Promise<RepoResponse<GroupDetailData | null>> {
    const webBase: string = BangumiRepository.currentWebBase();
    const res: HttpResult = await HttpClient.getHtml(`${webBase}/group/${encodeURIComponent(groupSlug)}`);
    if (!res.ok) {
      return new RepoResponse<GroupDetailData | null>(false, null, res.errorMessage);
    }
    const detail: GroupDetailData = HtmlParser.parseGroupDetail(res.body, groupSlug, webBase);
    if (detail.topics.length > 0 || detail.name.length > 0) {
      ResponseCacheStore.setText(`group_detail_${groupSlug}`, JSON.stringify(detail));
    }
    return new RepoResponse<GroupDetailData | null>(true, detail);
  }

  // ==================== Local Storage Helpers ====================

  static loadSearchHistory(): string[] {
    const raw: string = PreferencesStore.getString(PrefKeys.SEARCH_HISTORY, '[]');
    try {
      const arr: Object[] = JSON.parse(raw) as Object[];
      const result: string[] = [];
      for (let i: number = 0; i < arr.length; i++) {
        if (typeof arr[i] === 'string') {
          result.push(arr[i] as string);
        }
      }
      return result;
    } catch (e) {
      return [];
    }
  }

  static async saveSearchHistory(history: string[]): Promise<void> {
    await PreferencesStore.putString(PrefKeys.SEARCH_HISTORY, JSON.stringify(history));
  }

  static loadLocalTracked(): LocalTrackedRecord[] {
    const raw: string = PreferencesStore.getString(PrefKeys.LOCAL_TRACKED, '[]');
    try {
      const list: LocalTrackedRecordRaw[] = JSON.parse(raw) as LocalTrackedRecordRaw[];
      const result: LocalTrackedRecord[] = [];
      for (let i: number = 0; i < list.length; i++) {
        const entry: LocalTrackedRecordRaw = list[i];
        const rec: LocalTrackedRecord = new LocalTrackedRecord();
        rec.subjectId = entry.subjectId ?? 0;
        rec.subjectType = entry.subjectType ?? 2;
        rec.name = entry.name ?? '';
        rec.nameCn = entry.nameCn ?? '';
        rec.coverUrl = entry.coverUrl ?? '';
        rec.totalEpisodes = entry.totalEpisodes ?? 12;
        rec.watchedEpIds = Array.isArray(entry.watchedEpIds) ? entry.watchedEpIds : [];
        rec.wishEpIds = Array.isArray(entry.wishEpIds) ? entry.wishEpIds : [];
        rec.droppedEpIds = Array.isArray(entry.droppedEpIds) ? entry.droppedEpIds : [];
        rec.updatedAt = entry.updatedAt ?? 0;
        if (rec.subjectId > 0) {
          result.push(rec);
        }
      }
      return result;
    } catch (e) {
      return [];
    }
  }

  static async saveLocalTracked(records: LocalTrackedRecord[]): Promise<void> {
    await PreferencesStore.putString(PrefKeys.LOCAL_TRACKED, JSON.stringify(records));
  }

  static async addOrUpdateLocalTracked(
    subject: SubjectItem,
    watchedEpIds: number[],
    wishEpIds: number[] = [],
    droppedEpIds: number[] = []
  ): Promise<LocalTrackedRecord[]> {
    const list: LocalTrackedRecord[] = BangumiRepository.loadLocalTracked();
    let foundIdx: number = -1;
    for (let i: number = 0; i < list.length; i++) {
      if (list[i].subjectId === subject.id) {
        foundIdx = i;
        break;
      }
    }
    const rec: LocalTrackedRecord = new LocalTrackedRecord();
    rec.subjectId = subject.id;
    rec.subjectType = subject.subjectType;
    rec.name = subject.name;
    rec.nameCn = subject.nameCn;
    rec.coverUrl = subject.coverUrl;
    rec.totalEpisodes = subject.totalEpisodes > 0 ? subject.totalEpisodes : 12;
    rec.watchedEpIds = watchedEpIds;
    rec.wishEpIds = wishEpIds;
    rec.droppedEpIds = droppedEpIds;
    rec.updatedAt = Date.now();
    if (foundIdx >= 0) {
      list[foundIdx] = rec;
    } else {
      list.unshift(rec);
    }
    await BangumiRepository.saveLocalTracked(list);
    return list;
  }

  static async removeLocalTracked(subjectId: number): Promise<LocalTrackedRecord[]> {
    const list: LocalTrackedRecord[] = BangumiRepository.loadLocalTracked();
    const next: LocalTrackedRecord[] = [];
    for (let i: number = 0; i < list.length; i++) {
      if (list[i].subjectId !== subjectId) {
        next.push(list[i]);
      }
    }
    await BangumiRepository.saveLocalTracked(next);
    return next;
  }
}