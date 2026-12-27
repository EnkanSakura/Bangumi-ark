import { CollectionTypeCode, FilterOption, SubjectTypeCode } from '../common/Constants';
import { LocalTrackedRecord, UserCollectionItem } from '../model/BangumiModels';
import { BangumiRepository, PagedResult, RepoResponse } from '../model/BangumiRepository';
import { AppSessionStore } from './AppSessionStore';

@ObservedV2
export class TimelineViewModel {
  @Trace isLoadingMine: boolean = false;
  @Trace isRefreshing: boolean = false;
  @Trace mineError: string = '';

  @Trace mineCollectionType: number = CollectionTypeCode.DOING;
  @Trace mineSubjectType: number = SubjectTypeCode.ANIME;
  @Trace mineCollections: UserCollectionItem[] = [];
  @Trace mineTotal: number = 0;

  @Trace localTrackedRecords: LocalTrackedRecord[] = [];
  @Trace localTrackedCount: number = 0;
  @Trace localWatchedEpCount: number = 0;

  readonly mineStatusOptions: FilterOption[] = [
    new FilterOption('doing', '在看', CollectionTypeCode.DOING),
    new FilterOption('wish', '想看', CollectionTypeCode.WISH),
    new FilterOption('collect', '看过', CollectionTypeCode.COLLECT),
    new FilterOption('on_hold', '搁置', CollectionTypeCode.ON_HOLD),
    new FilterOption('dropped', '抛弃', CollectionTypeCode.DROPPED)
  ];

  readonly mineSubjectTypeOptions: FilterOption[] = [
    new FilterOption('anime', '动画', SubjectTypeCode.ANIME),
    new FilterOption('book', '书籍', SubjectTypeCode.BOOK),
    new FilterOption('game', '游戏', SubjectTypeCode.GAME),
    new FilterOption('music', '音乐', SubjectTypeCode.MUSIC),
    new FilterOption('real', '三次元', SubjectTypeCode.REAL)
  ];

  private lastMineVersion: number = -1;

  async ensureLoaded(): Promise<void> {
    this.refreshLocalSummary();
    const session: AppSessionStore = AppSessionStore.getInstance();
    if (this.lastMineVersion !== session.progressVersion) {
      await this.loadMineCollections(false);
    }
  }

  async selectMineStatus(statusCode: number): Promise<void> {
    if (this.mineCollectionType === statusCode && this.mineCollections.length > 0) {
      return;
    }
    this.mineCollectionType = statusCode;
    await this.loadMineCollections(false);
  }

  async selectMineSubjectType(typeCode: number): Promise<void> {
    if (this.mineSubjectType === typeCode && this.mineCollections.length > 0) {
      return;
    }
    this.mineSubjectType = typeCode;
    await this.loadMineCollections(false);
  }

  async refresh(): Promise<void> {
    this.isRefreshing = true;
    this.refreshLocalSummary();
    await this.loadMineCollections(true);
    this.isRefreshing = false;
  }

  refreshLocalSummary(): void {
    const localList: LocalTrackedRecord[] = BangumiRepository.loadLocalTracked();
    this.localTrackedRecords = localList;
    this.localTrackedCount = localList.length;
    let totalEp: number = 0;
    for (let i: number = 0; i < localList.length; i++) {
      totalEp += localList[i].watchedEpIds.length;
    }
    this.localWatchedEpCount = totalEp;
  }

  private hydrateCollections(rawList: UserCollectionItem[]): UserCollectionItem[] {
    const out: UserCollectionItem[] = [];
    for (let i: number = 0; i < rawList.length; i++) {
      const r: UserCollectionItem = rawList[i];
      const item: UserCollectionItem = new UserCollectionItem();
      item.subjectId = r.subjectId ?? 0;
      item.subjectType = r.subjectType ?? 2;
      item.collectionType = r.collectionType ?? 3;
      item.rate = r.rate ?? 0;
      item.comment = r.comment ?? '';
      item.epStatus = r.epStatus ?? 0;
      item.updatedAt = r.updatedAt ?? '';
      item.subjectName = r.subjectName ?? '';
      item.subjectNameCn = r.subjectNameCn ?? '';
      item.coverUrl = r.coverUrl ?? '';
      item.totalEpisodes = r.totalEpisodes ?? 0;
      item.score = r.score ?? 0;
      item.rank = r.rank ?? 0;
      item.airDate = r.airDate ?? '';
      out.push(item);
    }
    return out;
  }

  async loadMineCollections(silent: boolean): Promise<void> {
    const session: AppSessionStore = AppSessionStore.getInstance();
    this.lastMineVersion = session.progressVersion;
    this.refreshLocalSummary();
    if (!session.isLoggedIn || session.currentUser.username.length === 0) {
      this.mineCollections = [];
      this.mineTotal = 0;
      return;
    }
    const cacheKey: string = `timeline_mine_${session.currentUser.username}_${this.mineSubjectType}_${this.mineCollectionType}`;
    if (!silent) {
      const cached: UserCollectionItem[] | null = BangumiRepository.loadCachedJson<UserCollectionItem[]>(cacheKey);
      if (cached !== null && cached.length > 0) {
        this.mineCollections = this.hydrateCollections(cached);
      } else {
        this.isLoadingMine = true;
      }
    }
    this.mineError = '';
    const res: RepoResponse<PagedResult<UserCollectionItem>> = await BangumiRepository.fetchUserCollections(
      session.currentUser.username,
      this.mineSubjectType,
      this.mineCollectionType,
      session.accessToken,
      30,
      0
    );
    if (res.ok) {
      this.mineCollections = res.data.items;
      this.mineTotal = res.data.total;
      if (res.data.items.length > 0) {
        BangumiRepository.saveCachedJson<UserCollectionItem[]>(cacheKey, res.data.items);
      }
    } else if (this.mineCollections.length === 0) {
      this.mineError = res.errorMessage;
    }
    this.isLoadingMine = false;
  }
}