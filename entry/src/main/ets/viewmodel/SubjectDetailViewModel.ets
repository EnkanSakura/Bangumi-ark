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
  SubjectTagItem,
  SubjectTopicItem,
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

  private hydrateFromCache(subjectId: number, titleHint: string, coverHint: string): void {
    const cachedDetail: SubjectItem | null = BangumiRepository.loadCachedJson<SubjectItem>(`subj_detail_${subjectId}`);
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

    const cachedEps: EpisodeItem[] | null = BangumiRepository.loadCachedJson<EpisodeItem[]>(`subj_eps_${subjectId}`);
    if (cachedEps !== null && Array.isArray(cachedEps) && cachedEps.length > 0) {
      this.episodes = SubjectDetailViewModel.hydrateEpisodes(cachedEps);
    }

    const cachedChars: CharacterItem[] | null = BangumiRepository.loadCachedJson<CharacterItem[]>(`subj_chars_${subjectId}`);
    if (cachedChars !== null && Array.isArray(cachedChars) && cachedChars.length > 0) {
      this.characters = cachedChars;
    }

    const cachedStaff: StaffItem[] | null = BangumiRepository.loadCachedJson<StaffItem[]>(`subj_staff_${subjectId}`);
    if (cachedStaff !== null && Array.isArray(cachedStaff) && cachedStaff.length > 0) {
      this.staffList = cachedStaff;
    }

    const cachedRels: RelatedSubjectItem[] | null = BangumiRepository.loadCachedJson<RelatedSubjectItem[]>(`subj_rels_${subjectId}`);
    if (cachedRels !== null && Array.isArray(cachedRels) && cachedRels.length > 0) {
      this.relations = SubjectDetailViewModel.hydrateRelations(cachedRels);
    }

    const cachedBoard: SubjectBoardData | null = BangumiRepository.loadCachedJson<SubjectBoardData>(`subj_board_${subjectId}`);
    if (cachedBoard !== null) {
      if (Array.isArray(cachedBoard.blogs)) {
        this.blogs = cachedBoard.blogs;
      }
      if (Array.isArray(cachedBoard.topics)) {
        this.topics = cachedBoard.topics;
      }
    }

    const cachedCmts: SubjectCommentItem[] | null = BangumiRepository.loadCachedJson<SubjectCommentItem[]>(`subj_cmts_${subjectId}`);
    if (cachedCmts !== null && Array.isArray(cachedCmts) && cachedCmts.length > 0) {
      this.comments = cachedCmts;
    }

    const cachedAni: AnitabiSubjectData | null = BangumiRepository.loadCachedJson<AnitabiSubjectData>(`subj_anitabi_${subjectId}`);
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
      this.applyLocalTrackedState();
    }
  }

  async load(subjectId: number, titleHint: string, coverHint: string): Promise<void> {
    this.loadSeq = this.loadSeq + 1;
    const seq: number = this.loadSeq;
    this.subjectId = subjectId;

    this.errorMessage = '';
    this.episodesError = '';
    this.charsError = '';
    this.staffError = '';
    this.relationsError = '';
    this.boardError = '';
    this.commentsError = '';

    this.hydrateFromCache(subjectId, titleHint, coverHint);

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

    const shouldSkip = (hasCache: boolean, key: string): boolean => {
      return ImmersiveHelper.shouldSkipBackgroundRefresh(
        hasCache,
        wifiOnly,
        freshMin,
        ResponseCacheStore.getEntryAgeMinutes(key)
      );
    };

    // Launch every section independently so no slow API stalls any other section.
    const detailKey: string = `subj_detail_${subjectId}`;
    const hasDetailCache: boolean = this.subject.summary.length > 0 || this.subject.ratingTotal > 0;
    const detailTask: Promise<void> = shouldSkip(hasDetailCache, detailKey)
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

    const epTask: Promise<void> = shouldSkip(this.episodes.length > 0, `subj_eps_${subjectId}`)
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
            this.applyLocalTrackedState();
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

    const charTask: Promise<void> = shouldSkip(this.characters.length > 0, `subj_chars_${subjectId}`)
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

    const staffTask: Promise<void> = shouldSkip(this.staffList.length > 0, `subj_staff_${subjectId}`)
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

    const relTask: Promise<void> = shouldSkip(this.relations.length > 0, `subj_rels_${subjectId}`)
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

    const boardTask: Promise<void> = shouldSkip(this.blogs.length > 0 || this.topics.length > 0, `subj_board_${subjectId}`)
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

    const cmtTask: Promise<void> = shouldSkip(this.comments.length > 0, `subj_cmts_${subjectId}`)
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

    const anitabiTask: Promise<void> = shouldSkip(this.anitabiLoaded, `subj_anitabi_${subjectId}`)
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

  private applyLocalTrackedState(): void {
    const locals: LocalTrackedRecord[] = BangumiRepository.loadLocalTracked();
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
