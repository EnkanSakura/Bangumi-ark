import { CollectionTypeCode, FilterOption, SubjectTypeCode } from '../common/Constants';
import { LocalTrackedRecord, UserCollectionItem } from '../model/BangumiModels';
import { BangumiRepository, PagedResult, RepoResponse } from '../model/BangumiRepository';
import { AppSessionStore } from './AppSessionStore';

const MINE_STATUS_OPTIONS: FilterOption[] = [
  new FilterOption('doing', '在看', CollectionTypeCode.DOING),
  new FilterOption('wish', '想看', CollectionTypeCode.WISH),
  new FilterOption('collect', '看过', CollectionTypeCode.COLLECT),
  new FilterOption('on_hold', '搁置', CollectionTypeCode.ON_HOLD),
  new FilterOption('dropped', '抛弃', CollectionTypeCode.DROPPED)
];

const MINE_SUBJECT_TYPE_OPTIONS: FilterOption[] = [
  new FilterOption('anime', '动画', SubjectTypeCode.ANIME),
  new FilterOption('book', '书籍', SubjectTypeCode.BOOK),
  new FilterOption('game', '游戏', SubjectTypeCode.GAME),
  new FilterOption('music', '音乐', SubjectTypeCode.MUSIC),
  new FilterOption('real', '三次元', SubjectTypeCode.REAL)
];

@ObservedV2
export class TimelineFeedState {
  readonly subjectType: number;
  readonly statusType: number;
  @Trace items: UserCollectionItem[] = [];
  @Trace total: number = 0;
  @Trace isLoading: boolean = false;
  @Trace isRefreshing: boolean = false;
  @Trace errorMessage: string = '';
  @Trace initialized: boolean = false;

  constructor(subjectType: number, statusType: number) {
    this.subjectType = subjectType;
    this.statusType = statusType;
  }
}

@ObservedV2
export class TimelineViewModel {
  @Trace isRefreshingLocal: boolean = false;
  @Trace mineCollectionType: number = CollectionTypeCode.DOING;
  @Trace mineStatusIndex: number = 0;
  @Trace mineSubjectType: number = SubjectTypeCode.ANIME;
  @Trace mineSubjectTypeIndex: number = 0;

  @Trace localTrackedRecords: LocalTrackedRecord[] = [];
  @Trace localTrackedCount: number = 0;
  @Trace localWatchedEpCount: number = 0;

  readonly mineStatusOptions: FilterOption[] = MINE_STATUS_OPTIONS;
  readonly mineSubjectTypeOptions: FilterOption[] = MINE_SUBJECT_TYPE_OPTIONS;

  private readonly feedStates: TimelineFeedState[] = TimelineViewModel.createFeedStates();
  private readonly requestVersions: Map<string, number> = new Map<string, number>();
  private lastMineVersion: number = -1;
  private lastLoggedInUser: string = '';

  private static createFeedStates(): TimelineFeedState[] {
    const out: TimelineFeedState[] = [];
    for (let t: number = 0; t < MINE_SUBJECT_TYPE_OPTIONS.length; t++) {
      for (let s: number = 0; s < MINE_STATUS_OPTIONS.length; s++) {
        out.push(new TimelineFeedState(MINE_SUBJECT_TYPE_OPTIONS[t].code, MINE_STATUS_OPTIONS[s].code));
      }
    }
    return out;
  }

  private nextRequestVersion(key: string): number {
    const next: number = (this.requestVersions.get(key) ?? 0) + 1;
    this.requestVersions.set(key, next);
    return next;
  }

  private isLatestRequest(key: string, version: number): boolean {
    return (this.requestVersions.get(key) ?? 0) === version;
  }

  stateAt(typeIndex: number, statusIndex: number): TimelineFeedState {
    const safeType: number = (typeIndex >= 0 && typeIndex < this.mineSubjectTypeOptions.length) ? typeIndex : 0;
    const safeStatus: number = (statusIndex >= 0 && statusIndex < this.mineStatusOptions.length) ? statusIndex : 0;
    return this.feedStates[safeType * this.mineStatusOptions.length + safeStatus];
  }

  private resetFeedStates(): void {
    for (let i: number = 0; i < this.feedStates.length; i++) {
      const st: TimelineFeedState = this.feedStates[i];
      st.items = [];
      st.total = 0;
      st.isLoading = false;
      st.isRefreshing = false;
      st.errorMessage = '';
      st.initialized = false;
    }
  }

  async ensureLoaded(): Promise<void> {
    await this.refreshLocalSummary();
    const session: AppSessionStore = AppSessionStore.getInstance();
    const userKey: string = session.isLoggedIn ? session.currentUser.username : '';
    if (userKey !== this.lastLoggedInUser) {
      this.lastLoggedInUser = userKey;
      this.resetFeedStates();
      this.lastMineVersion = -1;
    }
    if (this.lastMineVersion !== session.progressVersion) {
      await this.loadMineCollections(false);
    }
  }

  async selectMineStatusByIndex(index: number): Promise<void> {
    if (index < 0 || index >= this.mineStatusOptions.length) {
      return;
    }
    this.mineStatusIndex = index;
    this.mineCollectionType = this.mineStatusOptions[index].code;
    AppSessionStore.getInstance().setBarsHidden(false);
    const st: TimelineFeedState = this.stateAt(this.mineSubjectTypeIndex, index);
    if (!st.initialized || (st.items.length === 0 && !st.isLoading && st.errorMessage.length === 0)) {
      await this.loadFeed(st, false);
    }
  }

  async selectMineSubjectTypeByIndex(index: number): Promise<void> {
    if (index < 0 || index >= this.mineSubjectTypeOptions.length) {
      return;
    }
    this.mineSubjectTypeIndex = index;
    this.mineSubjectType = this.mineSubjectTypeOptions[index].code;
    AppSessionStore.getInstance().setBarsHidden(false);
    const st: TimelineFeedState = this.stateAt(index, this.mineStatusIndex);
    if (!st.initialized || (st.items.length === 0 && !st.isLoading && st.errorMessage.length === 0)) {
      await this.loadFeed(st, false);
    }
  }

  async refresh(statusIndex?: number): Promise<void> {
    const session: AppSessionStore = AppSessionStore.getInstance();
    await this.refreshLocalSummary();
    if (!session.isLoggedIn || session.currentUser.username.length === 0) {
      this.isRefreshingLocal = true;
      await this.refreshLocalSummary();
      this.isRefreshingLocal = false;
      return;
    }
    const sIdx: number = statusIndex !== undefined ? statusIndex : this.mineStatusIndex;
    const st: TimelineFeedState = this.stateAt(this.mineSubjectTypeIndex, sIdx);
    st.isRefreshing = true;
    await this.loadFeed(st, true);
    st.isRefreshing = false;
  }

  async refreshLocalSummary(): Promise<void> {
    const localList: LocalTrackedRecord[] = await BangumiRepository.loadLocalTrackedAsync();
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
    await this.refreshLocalSummary();
    if (!session.isLoggedIn || session.currentUser.username.length === 0) {
      this.resetFeedStates();
      return;
    }
    await this.loadFeed(this.stateAt(this.mineSubjectTypeIndex, this.mineStatusIndex), silent);
  }

  async loadFeed(state: TimelineFeedState, silent: boolean): Promise<void> {
    const session: AppSessionStore = AppSessionStore.getInstance();
    if (!session.isLoggedIn || session.currentUser.username.length === 0) {
      this.resetFeedStates();
      return;
    }
    const cacheKey: string = `timeline_mine_${session.currentUser.username}_${state.subjectType}_${state.statusType}`;
    const reqVersion: number = this.nextRequestVersion(cacheKey);
    state.initialized = true;
    state.errorMessage = '';

    if (!silent) {
      if (state.items.length === 0) {
        const cached: UserCollectionItem[] | null = await BangumiRepository.loadCachedJsonAsync<UserCollectionItem[]>(cacheKey);
        if (cached !== null && cached.length > 0) {
          state.items = this.hydrateCollections(cached);
          state.isLoading = false;
        } else {
          state.isLoading = true;
        }
      }
    }

    const res: RepoResponse<PagedResult<UserCollectionItem>> = await BangumiRepository.fetchUserCollections(
      session.currentUser.username,
      state.subjectType,
      state.statusType,
      session.accessToken,
      30,
      0
    );
    if (!this.isLatestRequest(cacheKey, reqVersion)) {
      return;
    }
    if (res.ok) {
      state.items = res.data.items;
      state.total = res.data.total;
      if (res.data.items.length > 0) {
        BangumiRepository.saveCachedJson<UserCollectionItem[]>(cacheKey, res.data.items);
      }
    } else if (state.items.length === 0) {
      state.errorMessage = res.errorMessage;
    }
    state.isLoading = false;
  }
}
