import { CollectionTypeCode, EpisodeStatusCode, SubjectTypeCode } from '../common/Constants';
import {
  AnitabiPointItem,
  AnitabiSubjectData,
  ChannelBlogItem,
  CharacterItem,
  EpisodeItem,
  InfoboxRow,
  LocalTrackedRecord,
  RatingBucket,
  RelatedSubjectItem,
  StaffItem,
  SubjectBoardData,
  SubjectCommentItem,
  SubjectItem,
  SubjectReviewsPageData,
  SubjectTagItem,
  SubjectTopicItem,
  SubjectTopicsFullData,
  UserCollectionItem
} from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { ResponseCacheStore } from '../utils/ResponseCacheStore';
import { AppSessionStore } from './AppSessionStore';

@ObservedV2
export class SubjectDetailViewModel {
  @Trace isLoading: boolean = false;
  @Trace isLoadingDetail: boolean = false;
  @Trace isLoadingEpisodes: boolean = false;
  @Trace isLoadingChars: boolean = false;
  @Trace isLoadingStaff: boolean = false;
  @Trace isLoadingRelations: boolean = false;
  @Trace isLoadingBoard: boolean = false;
  @Trace isLoadingComments: boolean = false;
  @Trace isLoadingAnitabi: boolean = false;

  @Trace isSavingCollection: boolean = false;
  @Trace errorMessage: string = '';
  @Trace episodesError: string = '';
  @Trace charsError: string = '';
  @Trace staffError: string = '';
  @Trace relationsError: string = '';
  @Trace boardError: string = '';
  @Trace commentsError: string = '';

  @Trace subject: SubjectItem = new SubjectItem();
  @Trace episodes: EpisodeItem[] = [];
  @Trace characters: CharacterItem[] = [];
  @Trace staffList: StaffItem[] = [];
  @Trace relations: RelatedSubjectItem[] = [];
  @Trace blogs: ChannelBlogItem[] = [];
  @Trace topics: SubjectTopicItem[] = [];
  @Trace allReviews: ChannelBlogItem[] = [];
  @Trace reviewsPage: number = 0;
  @Trace reviewsTotalPages: number = 0;
  @Trace reviewsHasMore: boolean = false;
  @Trace isLoadingReviews: boolean = false;
  @Trace isLoadingMoreReviews: boolean = false;
  @Trace reviewsError: string = '';
  @Trace allTopics: SubjectTopicItem[] = [];
  @Trace isLoadingTopics: boolean = false;
  @Trace topicsError: string = '';
  @Trace comments: SubjectCommentItem[] = [];
  @Trace anitabi: AnitabiSubjectData = new AnitabiSubjectData();
  @Trace anitabiLoaded: boolean = false;

  @Trace userCollectionType: number = CollectionTypeCode.NONE;
  @Trace userRate: number = 0;
  @Trace userComment: string = '';
  @Trace isLocallyTracked: boolean = false;
  @Trace summaryExpanded: boolean = false;

  private subjectId: number = 0;
  private loadSeq: number = 0;
  private reviewsSeq: number = 0;
  private topicsSeq: number = 0;
  private hasReviewsFullCache: boolean = false;
  private hasTopicsFullCache: boolean = false;
  private lastReviewsFailWasLoadMore: boolean = false;

  @Computed
  get ratingStdDev(): number {
    return SubjectDetailViewModel.computeStdDev(this.subject.ratingBuckets);
  }

  @Computed
  get ratingVariance(): number {
    const std: number = this.ratingStdDev;
    return std * std;
  }

  static computeStdDev(buckets: RatingBucket[]): number {
    let totalCount: number = 0;
    let weightedSum: number = 0;
    for (let i: number = 0; i < buckets.length; i++) {
      totalCount += buckets[i].count;
      weightedSum += buckets[i].score * buckets[i].count;
    }
    if (totalCount <= 0) {
      return 0;
    }
    const mean: number = weightedSum / totalCount;
    let sqSum: number = 0;
    for (let i: number = 0; i < buckets.length; i++) {
      const diff: number = buckets[i].score - mean;
      sqSum += diff * diff * buckets[i].count;
    }
    return Math.sqrt(sqSum / totalCount);
  }

  static controversyLabel(stdDev: number): string {
    if (stdDev <= 0) {
      return '暂无';
    }
    if (stdDev < 1.15) {
      return '共识极高';
    }
    if (stdDev < 1.45) {
      return '口碑稳定';
    }
    if (stdDev < 1.75) {
      return '略有分歧';
    }
    return '争议较大';
  }

  ratingPercent(bucket: RatingBucket): number {
    if (this.subject.ratingTotal <= 0) {
      return 0;
    }
    return (bucket.count / this.subject.ratingTotal) * 100;
  }

  private static hydrateSubject(raw: SubjectItem): SubjectItem {
    const s: SubjectItem = new SubjectItem();
    s.id = raw.id ?? 0;
    s.subjectType = raw.subjectType ?? SubjectTypeCode.ANIME;
    s.name = raw.name ?? '';
    s.nameCn = raw.nameCn ?? '';
    s.summary = raw.summary ?? '';
    s.nsfw = raw.nsfw ?? false;
    s.airDate = raw.airDate ?? '';
    s.airWeekday = raw.airWeekday ?? 0;
    s.platform = raw.platform ?? '';
    s.coverUrl = raw.coverUrl ?? '';
    s.coverLargeUrl = raw.coverLargeUrl ?? '';
    s.score = raw.score ?? 0;
    s.ratingTotal = raw.ratingTotal ?? 0;
    s.rank = raw.rank ?? 0;
    s.totalEpisodes = raw.totalEpisodes ?? 0;
    s.doingCount = raw.doingCount ?? 0;
    s.wishCount = raw.wishCount ?? 0;
    s.collectCount = raw.collectCount ?? 0;
    s.onHoldCount = raw.onHoldCount ?? 0;
    s.droppedCount = raw.droppedCount ?? 0;
    if (Array.isArray(raw.tags)) {
      const tags: SubjectTagItem[] = [];
      for (let i: number = 0; i < raw.tags.length; i++) {
        tags.push(new SubjectTagItem(raw.tags[i].name ?? '', raw.tags[i].count ?? 0));
      }
      s.tags = tags;
    }
    if (Array.isArray(raw.ratingBuckets)) {
      const buckets: RatingBucket[] = [];
      for (let i: number = 0; i < raw.ratingBuckets.length; i++) {
        const b: RatingBucket = raw.ratingBuckets[i];
        buckets.push(new RatingBucket(b.score ?? 0, b.count ?? 0, b.ratio ?? 0));
      }
      s.ratingBuckets = buckets;
    }
    if (Array.isArray(raw.infobox)) {
      const rows: InfoboxRow[] = [];
      for (let i: number = 0; i < raw.infobox.length; i++) {
        rows.push(new InfoboxRow(raw.infobox[i].key ?? '', raw.infobox[i].value ?? ''));
      }
      s.infobox = rows;
    }
    return s;
  }

  private static hydrateEpisodes(rawList: EpisodeItem[]): EpisodeItem[] {
    const out: EpisodeItem[] = [];
    for (let i: number = 0; i < rawList.length; i++) {
      const r: EpisodeItem = rawList[i];
      const ep: EpisodeItem = new EpisodeItem();
      ep.id = r.id ?? 0;
      ep.subjectId = r.subjectId ?? 0;
      ep.epType = r.epType ?? 0;
      ep.sort = r.sort ?? 0;
      ep.epNumber = r.epNumber ?? 0;
      ep.name = r.name ?? '';
      ep.nameCn = r.nameCn ?? '';
      ep.airDate = r.airDate ?? '';
      ep.duration = r.duration ?? '';
      ep.commentCount = r.commentCount ?? 0;
      ep.desc = r.desc ?? '';
      ep.userStatus = r.userStatus ?? 0;
      if (ep.id > 0) {
        out.push(ep);
      }
    }
    return out;
  }

  private static hydrateRelations(rawList: RelatedSubjectItem[]): RelatedSubjectItem[] {
    const out: RelatedSubjectItem[] = [];
    for (let i: number = 0; i < rawList.length; i++) {
      const r: RelatedSubjectItem = rawList[i];
      const item: RelatedSubjectItem = new RelatedSubjectItem();
      item.id = r.id ?? 0;
      item.subjectType = r.subjectType ?? SubjectTypeCode.ANIME;
      item.name = r.name ?? '';
      item.nameCn = r.nameCn ?? '';
      item.relation = r.relation ?? '';
      item.coverUrl = r.coverUrl ?? '';
      if (item.id > 0) {
        out.push(item);
      }
    }
    return out;
  }

  private static hydrateAnitabi(raw: AnitabiSubjectData, subjectId: number): AnitabiSubjectData {
    const d: AnitabiSubjectData = new AnitabiSubjectData();
    d.subjectId = raw.subjectId ?? subjectId;
    d.city = raw.city ?? '';
    d.pointsLength = raw.pointsLength ?? 0;
    d.mapUrl = (raw.mapUrl ?? '').length > 0
      ? raw.mapUrl
      : `https://www.anitabi.cn/map?bangumiId=${subjectId}`;
    if (Array.isArray(raw.points)) {
      const pts: AnitabiPointItem[] = [];
      for (let i: number = 0; i < raw.points.length; i++) {
        const rp: AnitabiPointItem = raw.points[i];
        const pt: AnitabiPointItem = new AnitabiPointItem();
        pt.id = rp.id ?? '';
        pt.name = rp.name ?? '';
        pt.cn = rp.cn ?? '';
        pt.imageUrl = rp.imageUrl ?? '';
        pt.ep = rp.ep ?? 0;
        pt.seconds = rp.seconds ?? 0;
        pt.origin = rp.origin ?? '';
        pt.originUrl = rp.originUrl ?? '';
        pts.push(pt);
      }
      d.points = pts;
    }
    return d;
  }

  private static hydrateBlogItem(raw: ChannelBlogItem): ChannelBlogItem {
    const item: ChannelBlogItem = new ChannelBlogItem();
    item.id = raw.id ?? '';
    item.title = raw.title ?? '';
    item.coverUrl = raw.coverUrl ?? '';
    item.authorName = raw.authorName ?? '';
    item.subjectId = raw.subjectId ?? 0;
    item.subjectTitle = raw.subjectTitle ?? '';
    item.timeText = raw.timeText ?? '';
    item.replyText = raw.replyText ?? '';
    item.summary = raw.summary ?? '';
    item.webUrl = raw.webUrl ?? '';
    return item;
  }

  private static hydrateTopicItem(raw: SubjectTopicItem): SubjectTopicItem {
    const item: SubjectTopicItem = new SubjectTopicItem();
    item.topicId = raw.topicId ?? '';
    item.title = raw.title ?? '';
    item.authorName = raw.authorName ?? '';
    item.replyCount = raw.replyCount ?? 0;
    item.timeText = raw.timeText ?? '';
    item.webUrl = raw.webUrl ?? '';
    return item;
  }

  private static dedupBlogs(items: ChannelBlogItem[]): ChannelBlogItem[] {
    const seen: Set<string> = new Set<string>();
    const out: ChannelBlogItem[] = [];
    for (let i: number = 0; i < items.length; i++) {
      const b: ChannelBlogItem = items[i];
      if (b.id.length > 0) {
        if (seen.has(b.id)) {
          continue;
        }
        seen.add(b.id);
      }
      out.push(b);
    }
    return out;
  }

  private static dedupTopics(items: SubjectTopicItem[]): SubjectTopicItem[] {
    const seen: Set<string> = new Set<string>();
    const out: SubjectTopicItem[] = [];
    for (let i: number = 0; i < items.length; i++) {
      const t: SubjectTopicItem = items[i];
      if (t.topicId.length > 0) {
        if (seen.has(t.topicId)) {
          continue;
        }
        seen.add(t.topicId);
      }
      out.push(t);
    }
    return out;
  }

  private static hydrateReviewsPage(raw: SubjectReviewsPageData): SubjectReviewsPageData {
    const out: SubjectReviewsPageData = new SubjectReviewsPageData();
    const seen: Set<string> = new Set<string>();
    const items: ChannelBlogItem[] = [];
    if (Array.isArray(raw.items)) {
      for (let i: number = 0; i < raw.items.length; i++) {
        const hydrated: ChannelBlogItem = SubjectDetailViewModel.hydrateBlogItem(raw.items[i]);
        if (hydrated.id.length > 0 && !seen.has(hydrated.id)) {
          seen.add(hydrated.id);
          items.push(hydrated);
        }
      }
    }
    out.items = items;
    out.currentPage = (raw.currentPage ?? 0) > 0 ? raw.currentPage : (items.length > 0 ? 1 : 0);
    out.totalPages = (raw.totalPages ?? 0) >= out.currentPage ? raw.totalPages : out.currentPage;
    out.hasMore = items.length > 0 && (raw.hasMore ?? false) && out.currentPage < out.totalPages;
    return out;
  }

  private static hydrateTopicsFull(raw: SubjectTopicsFullData): SubjectTopicsFullData {
    const out: SubjectTopicsFullData = new SubjectTopicsFullData();
    const seen: Set<string> = new Set<string>();
    const items: SubjectTopicItem[] = [];
    if (Array.isArray(raw.items)) {
      for (let i: number = 0; i < raw.items.length; i++) {
        const hydrated: SubjectTopicItem = SubjectDetailViewModel.hydrateTopicItem(raw.items[i]);
        if (hydrated.topicId.length > 0 && !seen.has(hydrated.topicId)) {
          seen.add(hydrated.topicId);
          items.push(hydrated);
        }
      }
    }
    out.items = items;
    out.fetchedAtMs = raw.fetchedAtMs ?? 0;
    return out;
  }

  private async hydrateFromCacheAsync(subjectId: number, titleHint: string, coverHint: string): Promise<void> {
    const cachedTuple: [
      SubjectItem | null,
      EpisodeItem[] | null,
      CharacterItem[] | null,
      StaffItem[] | null,
      RelatedSubjectItem[] | null,
      SubjectBoardData | null,
      SubjectCommentItem[] | null,
      AnitabiSubjectData | null
    ] = await Promise.all([
      BangumiRepository.loadCachedJsonAsync<SubjectItem>(`subj_detail_${subjectId}`),
      BangumiRepository.loadCachedJsonAsync<EpisodeItem[]>(`subj_eps_${subjectId}`),
      BangumiRepository.loadCachedJsonAsync<CharacterItem[]>(`subj_chars_${subjectId}`),
      BangumiRepository.loadCachedJsonAsync<StaffItem[]>(`subj_staff_${subjectId}`),
      BangumiRepository.loadCachedJsonAsync<RelatedSubjectItem[]>(`subj_rels_${subjectId}`),
      BangumiRepository.loadCachedJsonAsync<SubjectBoardData>(`subj_board_${subjectId}`),
      BangumiRepository.loadCachedJsonAsync<SubjectCommentItem[]>(`subj_cmts_${subjectId}`),
      BangumiRepository.loadCachedJsonAsync<AnitabiSubjectData>(`subj_anitabi_${subjectId}`)
    ]);

    const cachedDetail: SubjectItem | null = cachedTuple[0];
    if (cachedDetail !== null && (cachedDetail.id ?? 0) > 0) {
      this.subject = SubjectDetailViewModel.hydrateSubject(cachedDetail);
    } else {
      const placeholder: SubjectItem = new SubjectItem();
      placeholder.id = subjectId;
      if (titleHint.length > 0) {
        placeholder.nameCn = titleHint;
      }
      if (coverHint.length > 0) {
        placeholder.coverUrl = coverHint;
      }
      this.subject = placeholder;
    }

    const cachedEps: EpisodeItem[] | null = cachedTuple[1];
    if (cachedEps !== null && Array.isArray(cachedEps) && cachedEps.length > 0) {
      this.episodes = SubjectDetailViewModel.hydrateEpisodes(cachedEps);
    }

    const cachedChars: CharacterItem[] | null = cachedTuple[2];
    if (cachedChars !== null && Array.isArray(cachedChars) && cachedChars.length > 0) {
      this.characters = cachedChars;
    }

    const cachedStaff: StaffItem[] | null = cachedTuple[3];
    if (cachedStaff !== null && Array.isArray(cachedStaff) && cachedStaff.length > 0) {
      this.staffList = cachedStaff;
    }

    const cachedRels: RelatedSubjectItem[] | null = cachedTuple[4];
    if (cachedRels !== null && Array.isArray(cachedRels) && cachedRels.length > 0) {
      this.relations = SubjectDetailViewModel.hydrateRelations(cachedRels);
    }

    const cachedBoard: SubjectBoardData | null = cachedTuple[5];
    if (cachedBoard !== null) {
      if (Array.isArray(cachedBoard.blogs)) {
        this.blogs = cachedBoard.blogs;
      }
      if (Array.isArray(cachedBoard.topics)) {
        this.topics = cachedBoard.topics;
      }
    }

    const cachedCmts: SubjectCommentItem[] | null = cachedTuple[6];
    if (cachedCmts !== null && Array.isArray(cachedCmts) && cachedCmts.length > 0) {
      this.comments = cachedCmts;
    }

    const cachedAni: AnitabiSubjectData | null = cachedTuple[7];
    if (cachedAni !== null) {
      this.anitabi = SubjectDetailViewModel.hydrateAnitabi(cachedAni, subjectId);
      this.anitabiLoaded = true;
    } else {
      const aniInit: AnitabiSubjectData = new AnitabiSubjectData();
      aniInit.subjectId = subjectId;
      aniInit.mapUrl = `https://www.anitabi.cn/map?bangumiId=${subjectId}`;
      this.anitabi = aniInit;
    }

    if (!AppSessionStore.getInstance().isLoggedIn) {
      await this.applyLocalTrackedStateAsync();
    }
  }

  async load(subjectId: number, titleHint: string, coverHint: string): Promise<void> {
    this.loadSeq = this.loadSeq + 1;
    this.reviewsSeq = this.reviewsSeq + 1;
    this.topicsSeq = this.topicsSeq + 1;
    const seq: number = this.loadSeq;
    this.subjectId = subjectId;

    this.errorMessage = '';
    this.episodesError = '';
    this.charsError = '';
    this.staffError = '';
    this.relationsError = '';
    this.boardError = '';
    this.commentsError = '';

    this.allReviews = [];
    this.reviewsPage = 0;
    this.reviewsTotalPages = 0;
    this.reviewsHasMore = false;
    this.isLoadingReviews = false;
    this.isLoadingMoreReviews = false;
    this.reviewsError = '';
    this.hasReviewsFullCache = false;
    this.lastReviewsFailWasLoadMore = false;

    this.allTopics = [];
    this.isLoadingTopics = false;
    this.topicsError = '';
    this.hasTopicsFullCache = false;

    await this.hydrateFromCacheAsync(subjectId, titleHint, coverHint);
    if (seq !== this.loadSeq) {
      return;
    }

    this.isLoadingDetail = this.subject.summary.length === 0 && this.subject.ratingTotal === 0;
    this.isLoadingEpisodes = this.episodes.length === 0;
    this.isLoadingChars = this.characters.length === 0;
    this.isLoadingStaff = this.staffList.length === 0;
    this.isLoadingRelations = this.relations.length === 0;
    this.isLoadingBoard = this.blogs.length === 0 && this.topics.length === 0;
    this.isLoadingComments = this.comments.length === 0;
    this.isLoadingAnitabi = !this.anitabiLoaded;
    this.isLoading = false;

    const session: AppSessionStore = AppSessionStore.getInstance();
    const token: string = session.isLoggedIn ? session.accessToken : '';
    const wifiOnly: boolean = session.settings.wifiOnlySilentRefresh;
    const freshMin: number = session.settings.cacheFreshMinutes;

    const shouldSkipAsync = async (hasCache: boolean, key: string): Promise<boolean> => {
      if (!hasCache) {
        return false;
      }
      return ImmersiveHelper.shouldSkipBackgroundRefresh(
        true,
        wifiOnly,
        freshMin,
        await ResponseCacheStore.getEntryAgeMinutesAsync(key)
      );
    };

    // Launch every section independently so no slow API stalls any other section.
    const detailKey: string = `subj_detail_${subjectId}`;
    const hasDetailCache: boolean = this.subject.summary.length > 0 || this.subject.ratingTotal > 0;
    const skipFlags: [boolean, boolean, boolean, boolean, boolean, boolean, boolean, boolean] = await Promise.all([
      shouldSkipAsync(hasDetailCache, detailKey),
      shouldSkipAsync(this.episodes.length > 0, `subj_eps_${subjectId}`),
      shouldSkipAsync(this.characters.length > 0, `subj_chars_${subjectId}`),
      shouldSkipAsync(this.staffList.length > 0, `subj_staff_${subjectId}`),
      shouldSkipAsync(this.relations.length > 0, `subj_rels_${subjectId}`),
      shouldSkipAsync(this.blogs.length > 0 || this.topics.length > 0, `subj_board_${subjectId}`),
      shouldSkipAsync(this.comments.length > 0, `subj_cmts_${subjectId}`),
      shouldSkipAsync(this.anitabiLoaded, `subj_anitabi_${subjectId}`)
    ]);
    if (seq !== this.loadSeq) {
      return;
    }

    const detailTask: Promise<void> = skipFlags[0]
      ? Promise.resolve()
      : BangumiRepository.fetchSubjectDetail(subjectId, token)
        .then((res: RepoResponse<SubjectItem | null>) => {
          if (seq !== this.loadSeq) {
            return;
          }
          if (res.ok && res.data !== null) {
            this.subject = res.data;
            BangumiRepository.saveCachedJson<SubjectItem>(detailKey, res.data);
            this.errorMessage = '';
          } else if (this.subject.summary.length === 0 && this.subject.ratingTotal === 0) {
            this.errorMessage = res.errorMessage;
          }
        })
        .finally(() => {
          if (seq === this.loadSeq) {
            this.isLoadingDetail = false;
          }
        });

    const epTask: Promise<void> = skipFlags[1]
      ? Promise.resolve()
      : (session.isLoggedIn
        ? BangumiRepository.fetchUserSubjectEpisodes(subjectId, token, 50)
        : BangumiRepository.fetchSubjectEpisodes(subjectId, 50, 0))
      .then(async (res: RepoResponse<EpisodeItem[]>) => {
        if (seq !== this.loadSeq) {
          return;
        }
        let finalRes: RepoResponse<EpisodeItem[]> = res;
        if (!res.ok && session.isLoggedIn) {
          finalRes = await BangumiRepository.fetchSubjectEpisodes(subjectId, 50, 0);
          if (seq !== this.loadSeq) {
            return;
          }
        }
        if (finalRes.ok) {
          this.episodes = finalRes.data;
          if (!session.isLoggedIn) {
            await this.applyLocalTrackedStateAsync();
          }
          if (finalRes.data.length > 0) {
            BangumiRepository.saveCachedJson<EpisodeItem[]>(`subj_eps_${subjectId}`, finalRes.data);
          }
          this.episodesError = '';
        } else if (this.episodes.length === 0) {
          this.episodesError = finalRes.errorMessage;
        }
      })
      .finally(() => {
        if (seq === this.loadSeq) {
          this.isLoadingEpisodes = false;
        }
      });

    const colTask: Promise<void> = (session.isLoggedIn && session.currentUser.username.length > 0)
      ? BangumiRepository.fetchUserSubjectCollection(session.currentUser.username, subjectId, token)
        .then((res: RepoResponse<UserCollectionItem | null>) => {
          if (seq !== this.loadSeq) {
            return;
          }
          if (res.ok && res.data !== null) {
            this.userCollectionType = res.data.collectionType;
            this.userRate = res.data.rate;
            this.userComment = res.data.comment;
          }
        })
      : Promise.resolve();

    const charTask: Promise<void> = skipFlags[2]
      ? Promise.resolve()
      : BangumiRepository.fetchSubjectCharacters(subjectId)
      .then((res: RepoResponse<CharacterItem[]>) => {
        if (seq !== this.loadSeq) {
          return;
        }
        if (res.ok) {
          this.characters = res.data;
          if (res.data.length > 0) {
            BangumiRepository.saveCachedJson<CharacterItem[]>(`subj_chars_${subjectId}`, res.data);
          }
          this.charsError = '';
        } else if (this.characters.length === 0) {
          this.charsError = res.errorMessage;
        }
      })
      .finally(() => {
        if (seq === this.loadSeq) {
          this.isLoadingChars = false;
        }
      });

    const staffTask: Promise<void> = skipFlags[3]
      ? Promise.resolve()
      : BangumiRepository.fetchSubjectPersons(subjectId)
      .then((res: RepoResponse<StaffItem[]>) => {
        if (seq !== this.loadSeq) {
          return;
        }
        if (res.ok) {
          this.staffList = res.data;
          if (res.data.length > 0) {
            BangumiRepository.saveCachedJson<StaffItem[]>(`subj_staff_${subjectId}`, res.data);
          }
          this.staffError = '';
        } else if (this.staffList.length === 0) {
          this.staffError = res.errorMessage;
        }
      })
      .finally(() => {
        if (seq === this.loadSeq) {
          this.isLoadingStaff = false;
        }
      });

    const relTask: Promise<void> = skipFlags[4]
      ? Promise.resolve()
      : BangumiRepository.fetchSubjectRelations(subjectId)
      .then((res: RepoResponse<RelatedSubjectItem[]>) => {
        if (seq !== this.loadSeq) {
          return;
        }
        if (res.ok) {
          this.relations = res.data;
          if (res.data.length > 0) {
            BangumiRepository.saveCachedJson<RelatedSubjectItem[]>(`subj_rels_${subjectId}`, res.data);
          }
          this.relationsError = '';
        } else if (this.relations.length === 0) {
          this.relationsError = res.errorMessage;
        }
      })
      .finally(() => {
        if (seq === this.loadSeq) {
          this.isLoadingRelations = false;
        }
      });

    const boardTask: Promise<void> = skipFlags[5]
      ? Promise.resolve()
      : BangumiRepository.fetchSubjectBoard(subjectId)
      .then((res: RepoResponse<SubjectBoardData>) => {
        if (seq !== this.loadSeq) {
          return;
        }
        if (res.ok) {
          this.blogs = res.data.blogs;
          this.topics = res.data.topics;
          if (res.data.blogs.length > 0 || res.data.topics.length > 0) {
            BangumiRepository.saveCachedJson<SubjectBoardData>(`subj_board_${subjectId}`, res.data);
          }
          this.boardError = '';
        } else if (this.blogs.length === 0 && this.topics.length === 0) {
          this.boardError = res.errorMessage;
        }
      })
      .finally(() => {
        if (seq === this.loadSeq) {
          this.isLoadingBoard = false;
        }
      });

    const cmtTask: Promise<void> = skipFlags[6]
      ? Promise.resolve()
      : BangumiRepository.fetchSubjectComments(subjectId)
      .then((res: RepoResponse<SubjectCommentItem[]>) => {
        if (seq !== this.loadSeq) {
          return;
        }
        if (res.ok) {
          this.comments = res.data;
          if (res.data.length > 0) {
            BangumiRepository.saveCachedJson<SubjectCommentItem[]>(`subj_cmts_${subjectId}`, res.data);
          }
          this.commentsError = '';
        } else if (this.comments.length === 0) {
          this.commentsError = res.errorMessage;
        }
      })
      .finally(() => {
        if (seq === this.loadSeq) {
          this.isLoadingComments = false;
        }
      });

    const anitabiTask: Promise<void> = skipFlags[7]
      ? Promise.resolve()
      : BangumiRepository.fetchAnitabiLandmarks(subjectId)
      .then((res: RepoResponse<AnitabiSubjectData>) => {
        if (seq !== this.loadSeq) {
          return;
        }
        if (res.ok) {
          this.anitabi = res.data;
          BangumiRepository.saveCachedJson<AnitabiSubjectData>(`subj_anitabi_${subjectId}`, res.data);
        }
        this.anitabiLoaded = true;
      })
      .finally(() => {
        if (seq === this.loadSeq) {
          this.isLoadingAnitabi = false;
        }
      });

    await Promise.all([detailTask, epTask, colTask, charTask, staffTask, relTask, boardTask, cmtTask, anitabiTask]);
  }

  async openReviewsSheet(forceRefresh: boolean = false): Promise<void> {
    const targetSubjectId: number = this.subjectId;
    if (targetSubjectId <= 0) {
      return;
    }
    if (this.isLoadingReviews && !forceRefresh) {
      return;
    }

    const cacheKey: string = `subj_reviews_${targetSubjectId}`;
    if (this.allReviews.length === 0) {
      const cachedRaw: SubjectReviewsPageData | null =
        await BangumiRepository.loadCachedJsonAsync<SubjectReviewsPageData>(cacheKey);
      if (cachedRaw !== null) {
        const cached: SubjectReviewsPageData = SubjectDetailViewModel.hydrateReviewsPage(cachedRaw);
        if (cached.items.length > 0) {
          this.allReviews = cached.items;
          this.reviewsPage = cached.currentPage;
          this.reviewsTotalPages = cached.totalPages;
          this.reviewsHasMore = cached.hasMore;
          this.hasReviewsFullCache = true;
        }
      }
      if (this.allReviews.length === 0 && this.blogs.length > 0) {
        this.allReviews = this.blogs.slice();
        this.reviewsPage = 0;
        this.reviewsTotalPages = 0;
        this.reviewsHasMore = false;
        this.hasReviewsFullCache = false;
      }
    }

    const session: AppSessionStore = AppSessionStore.getInstance();
    if (
      !forceRefresh &&
      this.hasReviewsFullCache &&
      ImmersiveHelper.shouldSkipBackgroundRefresh(
        true,
        session.settings.wifiOnlySilentRefresh,
        session.settings.cacheFreshMinutes,
        await ResponseCacheStore.getEntryAgeMinutesAsync(cacheKey)
      )
    ) {
      return;
    }

    this.reviewsSeq = this.reviewsSeq + 1;
    const seq: number = this.reviewsSeq;
    this.reviewsError = '';
    this.lastReviewsFailWasLoadMore = false;
    this.isLoadingReviews = true;
    this.isLoadingMoreReviews = false;

    try {
      const res: RepoResponse<SubjectReviewsPageData> =
        await BangumiRepository.fetchSubjectReviews(targetSubjectId, 1);
      if (seq !== this.reviewsSeq || targetSubjectId !== this.subjectId) {
        return;
      }
      if (res.ok) {
        const deduped: ChannelBlogItem[] = SubjectDetailViewModel.dedupBlogs(res.data.items);
        if (deduped.length > 0) {
          this.allReviews = deduped;
          this.reviewsPage = res.data.currentPage;
          this.reviewsTotalPages = res.data.totalPages;
          this.reviewsHasMore = res.data.hasMore;
          this.reviewsError = '';
          this.hasReviewsFullCache = true;
          const payload: SubjectReviewsPageData = new SubjectReviewsPageData();
          payload.items = deduped;
          payload.currentPage = res.data.currentPage;
          payload.totalPages = res.data.totalPages;
          payload.hasMore = res.data.hasMore;
          BangumiRepository.saveCachedJson<SubjectReviewsPageData>(cacheKey, payload);
        } else if (this.allReviews.length > 0) {
          this.reviewsError = '未获取到最新日志，点击重试';
          this.lastReviewsFailWasLoadMore = false;
        } else {
          this.reviewsPage = res.data.currentPage;
          this.reviewsTotalPages = res.data.totalPages;
          this.reviewsHasMore = false;
          this.reviewsError = '';
        }
      } else {
        this.reviewsError = res.errorMessage.length > 0 ? res.errorMessage : '日志加载失败，请重试';
        this.lastReviewsFailWasLoadMore = false;
      }
    } finally {
      if (seq === this.reviewsSeq && targetSubjectId === this.subjectId) {
        this.isLoadingReviews = false;
      }
    }
  }

  async loadMoreReviews(): Promise<void> {
    const targetSubjectId: number = this.subjectId;
    if (
      targetSubjectId <= 0 ||
      !this.reviewsHasMore ||
      this.isLoadingReviews ||
      this.isLoadingMoreReviews
    ) {
      return;
    }

    const nextPage: number = this.reviewsPage < 1 ? 1 : this.reviewsPage + 1;
    const cacheKey: string = `subj_reviews_${targetSubjectId}`;
    this.reviewsSeq = this.reviewsSeq + 1;
    const seq: number = this.reviewsSeq;
    this.reviewsError = '';
    this.lastReviewsFailWasLoadMore = false;
    this.isLoadingMoreReviews = true;

    try {
      const res: RepoResponse<SubjectReviewsPageData> =
        await BangumiRepository.fetchSubjectReviews(targetSubjectId, nextPage);
      if (seq !== this.reviewsSeq || targetSubjectId !== this.subjectId) {
        return;
      }
      if (res.ok) {
        const seen: Set<string> = new Set<string>();
        const merged: ChannelBlogItem[] = [];
        for (let i: number = 0; i < this.allReviews.length; i++) {
          const existing: ChannelBlogItem = this.allReviews[i];
          if (existing.id.length > 0) {
            seen.add(existing.id);
          }
          merged.push(existing);
        }
        let addedCount: number = 0;
        for (let i: number = 0; i < res.data.items.length; i++) {
          const incoming: ChannelBlogItem = res.data.items[i];
          if (incoming.id.length > 0 && seen.has(incoming.id)) {
            continue;
          }
          if (incoming.id.length > 0) {
            seen.add(incoming.id);
          }
          merged.push(incoming);
          addedCount = addedCount + 1;
        }
        this.allReviews = merged;
        this.reviewsPage = res.data.currentPage >= nextPage ? res.data.currentPage : nextPage;
        this.reviewsTotalPages = res.data.totalPages >= this.reviewsPage ? res.data.totalPages : this.reviewsPage;
        this.reviewsHasMore = addedCount > 0 && res.data.hasMore;
        this.reviewsError = '';
        if (merged.length > 0) {
          this.hasReviewsFullCache = true;
          const payload: SubjectReviewsPageData = new SubjectReviewsPageData();
          payload.items = merged;
          payload.currentPage = this.reviewsPage;
          payload.totalPages = this.reviewsTotalPages;
          payload.hasMore = this.reviewsHasMore;
          BangumiRepository.saveCachedJson<SubjectReviewsPageData>(cacheKey, payload);
        }
      } else {
        this.reviewsError = res.errorMessage.length > 0 ? res.errorMessage : '加载更多失败，点击重试';
        this.lastReviewsFailWasLoadMore = true;
      }
    } finally {
      if (seq === this.reviewsSeq && targetSubjectId === this.subjectId) {
        this.isLoadingMoreReviews = false;
      }
    }
  }

  async retryReviews(): Promise<void> {
    if (this.lastReviewsFailWasLoadMore && this.reviewsHasMore) {
      await this.loadMoreReviews();
      return;
    }
    await this.openReviewsSheet(true);
  }

  async openTopicsSheet(forceRefresh: boolean = false): Promise<void> {
    const targetSubjectId: number = this.subjectId;
    if (targetSubjectId <= 0) {
      return;
    }
    if (this.isLoadingTopics && !forceRefresh) {
      return;
    }

    const cacheKey: string = `subj_topics_full_${targetSubjectId}`;
    if (this.allTopics.length === 0) {
      const cachedRaw: SubjectTopicsFullData | null =
        await BangumiRepository.loadCachedJsonAsync<SubjectTopicsFullData>(cacheKey);
      if (cachedRaw !== null) {
        const cached: SubjectTopicsFullData = SubjectDetailViewModel.hydrateTopicsFull(cachedRaw);
        if (cached.items.length > 0) {
          this.allTopics = cached.items;
          this.hasTopicsFullCache = true;
        }
      }
      if (this.allTopics.length === 0 && this.topics.length > 0) {
        this.allTopics = this.topics.slice();
        this.hasTopicsFullCache = false;
      }
    }

    const session: AppSessionStore = AppSessionStore.getInstance();
    if (
      !forceRefresh &&
      this.hasTopicsFullCache &&
      ImmersiveHelper.shouldSkipBackgroundRefresh(
        true,
        session.settings.wifiOnlySilentRefresh,
        session.settings.cacheFreshMinutes,
        await ResponseCacheStore.getEntryAgeMinutesAsync(cacheKey)
      )
    ) {
      return;
    }

    this.topicsSeq = this.topicsSeq + 1;
    const seq: number = this.topicsSeq;
    this.topicsError = '';
    this.isLoadingTopics = true;

    try {
      const res: RepoResponse<SubjectTopicItem[]> =
        await BangumiRepository.fetchSubjectBoardTopicsFull(targetSubjectId);
      if (seq !== this.topicsSeq || targetSubjectId !== this.subjectId) {
        return;
      }
      if (res.ok) {
        const deduped: SubjectTopicItem[] = SubjectDetailViewModel.dedupTopics(res.data);
        if (deduped.length > 0) {
          this.allTopics = deduped;
          this.topicsError = '';
          this.hasTopicsFullCache = true;
          const payload: SubjectTopicsFullData = new SubjectTopicsFullData();
          payload.items = deduped;
          payload.fetchedAtMs = Date.now();
          BangumiRepository.saveCachedJson<SubjectTopicsFullData>(cacheKey, payload);
        } else if (this.allTopics.length > 0) {
          this.topicsError = '未获取到最新帖子，点击重试';
        } else {
          this.topicsError = '';
        }
      } else {
        this.topicsError = res.errorMessage.length > 0 ? res.errorMessage : '帖子加载失败，请重试';
      }
    } finally {
      if (seq === this.topicsSeq && targetSubjectId === this.subjectId) {
        this.isLoadingTopics = false;
      }
    }
  }

  private async applyLocalTrackedStateAsync(): Promise<void> {
    const locals: LocalTrackedRecord[] = await BangumiRepository.loadLocalTrackedAsync();
    for (let i: number = 0; i < locals.length; i++) {
      if (locals[i].subjectId === this.subjectId) {
        this.isLocallyTracked = true;
        const watchedSet: Set<number> = new Set<number>(locals[i].watchedEpIds);
        const wishSet: Set<number> = new Set<number>(locals[i].wishEpIds);
        const dropSet: Set<number> = new Set<number>(locals[i].droppedEpIds);
        const updated: EpisodeItem[] = [];
        for (let j: number = 0; j < this.episodes.length; j++) {
          const ep: EpisodeItem = this.episodes[j];
          if (watchedSet.has(ep.id)) {
            ep.userStatus = EpisodeStatusCode.WATCHED;
          } else if (wishSet.has(ep.id)) {
            ep.userStatus = EpisodeStatusCode.WISH;
          } else if (dropSet.has(ep.id)) {
            ep.userStatus = EpisodeStatusCode.DROPPED;
          } else {
            ep.userStatus = EpisodeStatusCode.NOT_COLLECTED;
          }
          updated.push(ep);
        }
        this.episodes = updated;
        return;
      }
    }
    this.isLocallyTracked = false;
  }

  private async persistLocalEpisodes(): Promise<void> {
    const watchedIds: number[] = [];
    const wishIds: number[] = [];
    const droppedIds: number[] = [];
    for (let i: number = 0; i < this.episodes.length; i++) {
      const st: number = this.episodes[i].userStatus;
      if (st === EpisodeStatusCode.WATCHED) {
        watchedIds.push(this.episodes[i].id);
      } else if (st === EpisodeStatusCode.WISH) {
        wishIds.push(this.episodes[i].id);
      } else if (st === EpisodeStatusCode.DROPPED) {
        droppedIds.push(this.episodes[i].id);
      }
    }
    await BangumiRepository.addOrUpdateLocalTracked(this.subject, watchedIds, wishIds, droppedIds);
    this.isLocallyTracked = true;
  }

  toggleSummary(): void {
    this.summaryExpanded = !this.summaryExpanded;
  }

  async toggleLocalTrack(): Promise<string> {
    if (this.isLocallyTracked) {
      await BangumiRepository.removeLocalTracked(this.subjectId);
      this.isLocallyTracked = false;
      AppSessionStore.getInstance().notifyProgressChanged();
      return '已从本地追番移除';
    }
    await this.persistLocalEpisodes();
    AppSessionStore.getInstance().notifyProgressChanged();
    return '已加入本地追番进度';
  }

  async saveLocalTrack(): Promise<string> {
    await this.persistLocalEpisodes();
    AppSessionStore.getInstance().notifyProgressChanged();
    return '已保存至本地追番格子';
  }

  async saveCloudCollection(collectionType: number, rate: number, comment: string): Promise<string> {
    const session: AppSessionStore = AppSessionStore.getInstance();
    if (!session.isLoggedIn) {
      return '请先绑定 Bangumi Token';
    }
    this.isSavingCollection = true;
    try {
      const res: RepoResponse<boolean> = await BangumiRepository.updateUserSubjectCollection(
        this.subjectId,
        collectionType,
        rate,
        comment,
        session.accessToken
      );
      if (res.ok) {
        this.userCollectionType = collectionType;
        this.userRate = rate;
        this.userComment = comment;
        session.notifyProgressChanged();
        return '收藏与评价已同步至 Bangumi';
      }
      return res.errorMessage.length > 0 ? res.errorMessage : '同步收藏失败';
    } finally {
      this.isSavingCollection = false;
    }
  }

  async toggleEpisodeWatched(ep: EpisodeItem): Promise<string> {
    const nextStatus: number = ep.userStatus === EpisodeStatusCode.WATCHED
      ? EpisodeStatusCode.NOT_COLLECTED
      : EpisodeStatusCode.WATCHED;
    return this.setEpisodeStatus(ep, nextStatus);
  }

  async setEpisodeStatus(ep: EpisodeItem, nextStatus: number): Promise<string> {
    const prevStatus: number = ep.userStatus;
    const updated: EpisodeItem[] = [];
    for (let i: number = 0; i < this.episodes.length; i++) {
      const item: EpisodeItem = this.episodes[i];
      if (item.id === ep.id) {
        item.userStatus = nextStatus;
      }
      updated.push(item);
    }
    this.episodes = updated;

    const session: AppSessionStore = AppSessionStore.getInstance();
    if (session.isLoggedIn) {
      if (this.userCollectionType === CollectionTypeCode.NONE) {
        await BangumiRepository.updateUserSubjectCollection(
          this.subjectId,
          CollectionTypeCode.DOING,
          this.userRate,
          this.userComment,
          session.accessToken
        );
        this.userCollectionType = CollectionTypeCode.DOING;
      }
      const res: RepoResponse<boolean> = await BangumiRepository.updateUserEpisodeStatus(
        ep.id,
        nextStatus,
        session.accessToken
      );
      if (!res.ok) {
        ep.userStatus = prevStatus;
        this.episodes = this.episodes.slice();
        return res.errorMessage.length > 0 ? res.errorMessage : '章节同步失败';
      }
      session.notifyProgressChanged();
      return `已同步：第 ${ep.displayNumber()} 话 → ${EpisodeStatusCode.label(nextStatus)}`;
    } else {
      await this.persistLocalEpisodes();
      session.notifyProgressChanged();
      return `第 ${ep.displayNumber()} 话已设为「${EpisodeStatusCode.label(nextStatus)}」（本地）`;
    }
  }

  async watchUpToEpisode(targetEp: EpisodeItem): Promise<string> {
    const prevSnapshot: number[] = [];
    const targetIds: number[] = [];
    const updated: EpisodeItem[] = [];

    for (let i: number = 0; i < this.episodes.length; i++) {
      const item: EpisodeItem = this.episodes[i];
      prevSnapshot.push(item.userStatus);
      if (item.sort <= targetEp.sort && item.userStatus !== EpisodeStatusCode.WATCHED) {
        item.userStatus = EpisodeStatusCode.WATCHED;
        targetIds.push(item.id);
      }
      updated.push(item);
    }

    if (targetIds.length === 0) {
      return `第 ${targetEp.displayNumber()} 话及之前均已看过`;
    }
    this.episodes = updated;

    const session: AppSessionStore = AppSessionStore.getInstance();
    if (session.isLoggedIn) {
      if (this.userCollectionType === CollectionTypeCode.NONE) {
        await BangumiRepository.updateUserSubjectCollection(
          this.subjectId,
          CollectionTypeCode.DOING,
          this.userRate,
          this.userComment,
          session.accessToken
        );
        this.userCollectionType = CollectionTypeCode.DOING;
      }
      const res: RepoResponse<boolean> = await BangumiRepository.batchUpdateUserEpisodes(
        this.subjectId,
        targetIds,
        EpisodeStatusCode.WATCHED,
        session.accessToken
      );
      if (!res.ok) {
        const rollback: EpisodeItem[] = [];
        for (let i: number = 0; i < this.episodes.length; i++) {
          this.episodes[i].userStatus = prevSnapshot[i];
          rollback.push(this.episodes[i]);
        }
        this.episodes = rollback;
        return res.errorMessage.length > 0 ? res.errorMessage : '批量同步失败';
      }
      session.notifyProgressChanged();
      return `已批量看到第 ${targetEp.displayNumber()} 话（共更新 ${targetIds.length} 话）`;
    } else {
      await this.persistLocalEpisodes();
      session.notifyProgressChanged();
      return `已看到第 ${targetEp.displayNumber()} 话（本地更新 ${targetIds.length} 话）`;
    }
  }
}
