import { CollectionTypeCode, EpisodeStatusCode, FilterOption, SubjectTypeCode } from '../common/Constants';
import {
  CalendarDayGroup,
  EpisodeItem,
  LocalTrackedRecord,
  SubjectItem,
  UserCollectionItem
} from '../model/BangumiModels';
import { BangumiRepository, PagedResult, RepoResponse } from '../model/BangumiRepository';
import { AppSessionStore } from './AppSessionStore';

interface CachedProgressCard {
  subjectId: number;
  subjectType: number;
  title: string;
  subTitle: string;
  coverUrl: string;
  totalEpisodes: number;
  watchedCount: number;
  episodes: EpisodeItem[];
}

@ObservedV2
export class ProgressSubjectCardVM {
  @Trace subjectId: number = 0;
  @Trace subjectType: number = SubjectTypeCode.ANIME;
  @Trace title: string = '';
  @Trace subTitle: string = '';
  @Trace coverUrl: string = '';
  @Trace totalEpisodes: number = 0;
  @Trace watchedCount: number = 0;
  @Trace isCloud: boolean = false;
  @Trace isSyncing: boolean = false;
  @Trace episodes: EpisodeItem[] = [];

  @Computed
  get progressRatio(): number {
    const denom: number = this.totalEpisodes > 0 ? this.totalEpisodes : (this.episodes.length > 0 ? this.episodes.length : 1);
    const ratio: number = this.watchedCount / denom;
    return ratio > 1 ? 1 : ratio;
  }

  @Computed
  get progressLabel(): string {
    const denom: number = this.totalEpisodes > 0 ? this.totalEpisodes : this.episodes.length;
    return denom > 0 ? `${this.watchedCount} / ${denom}` : `已看 ${this.watchedCount} 话`;
  }

  nextUnwatchedEpisode(): EpisodeItem | null {
    for (let i: number = 0; i < this.episodes.length; i++) {
      if (this.episodes[i].userStatus !== EpisodeStatusCode.WATCHED &&
        this.episodes[i].userStatus !== EpisodeStatusCode.DROPPED) {
        return this.episodes[i];
      }
    }
    return null;
  }
}

@ObservedV2
export class ProgressFilterState {
  readonly filterType: number;
  @Trace cards: ProgressSubjectCardVM[] = [];
  @Trace isLoading: boolean = false;
  @Trace isRefreshing: boolean = false;
  @Trace errorMessage: string = '';
  @Trace initialized: boolean = false;

  constructor(filterType: number) {
    this.filterType = filterType;
  }
}

@ObservedV2
export class ProgressViewModel {
  @Trace selectedFilterType: number = CollectionTypeCode.DOING;
  @Trace selectedFilterIndex: number = 0;

  readonly filterOptions: FilterOption[] = [
    new FilterOption('doing', '在看', CollectionTypeCode.DOING),
    new FilterOption('wish', '想看', CollectionTypeCode.WISH),
    new FilterOption('on_hold', '搁置', CollectionTypeCode.ON_HOLD)
  ];

  readonly localState: ProgressFilterState = new ProgressFilterState(0);
  private readonly cloudStates: ProgressFilterState[] = [
    new ProgressFilterState(CollectionTypeCode.DOING),
    new ProgressFilterState(CollectionTypeCode.WISH),
    new ProgressFilterState(CollectionTypeCode.ON_HOLD)
  ];
  private readonly requestVersions: Map<string, number> = new Map<string, number>();

  private lastLoadedVersion: number = -1;
  private lastLoggedInUser: string = '';
  private hasLoadedOnce: boolean = false;

  private nextRequestVersion(key: string): number {
    const next: number = (this.requestVersions.get(key) ?? 0) + 1;
    this.requestVersions.set(key, next);
    return next;
  }

  private isLatestRequest(key: string, version: number): boolean {
    return (this.requestVersions.get(key) ?? 0) === version;
  }

  indexOfFilter(collectionType: number): number {
    for (let i: number = 0; i < this.filterOptions.length; i++) {
      if (this.filterOptions[i].code === collectionType) {
        return i;
      }
    }
    return 0;
  }

  stateAt(index: number): ProgressFilterState {
    if (index >= 0 && index < this.cloudStates.length) {
      return this.cloudStates[index];
    }
    return this.cloudStates[0];
  }

  activeState(): ProgressFilterState {
    const session: AppSessionStore = AppSessionStore.getInstance();
    if (session.isLoggedIn && session.currentUser.username.length > 0) {
      return this.stateAt(this.selectedFilterIndex);
    }
    return this.localState;
  }

  private resetCloudStates(): void {
    for (let i: number = 0; i < this.cloudStates.length; i++) {
      const st: ProgressFilterState = this.cloudStates[i];
      st.cards = [];
      st.isLoading = false;
      st.isRefreshing = false;
      st.errorMessage = '';
      st.initialized = false;
    }
  }

  async ensureLoaded(): Promise<void> {
    const session: AppSessionStore = AppSessionStore.getInstance();
    const userKey: string = session.isLoggedIn ? session.currentUser.username : '';
    if (userKey !== this.lastLoggedInUser) {
      this.lastLoggedInUser = userKey;
      this.resetCloudStates();
      this.hasLoadedOnce = false;
    }
    if (this.hasLoadedOnce && this.lastLoadedVersion === session.progressVersion) {
      return;
    }
    this.hasLoadedOnce = true;
    await this.loadProgress(false);
  }

  async refresh(filterIndex?: number): Promise<void> {
    const session: AppSessionStore = AppSessionStore.getInstance();
    if (session.isLoggedIn && session.currentUser.username.length > 0) {
      const idx: number = filterIndex !== undefined ? filterIndex : this.selectedFilterIndex;
      const st: ProgressFilterState = this.stateAt(idx);
      st.isRefreshing = true;
      await this.loadCloudProgress(session, st, true);
      st.isRefreshing = false;
      return;
    }
    this.localState.isRefreshing = true;
    await this.loadLocalProgress(true);
    this.localState.isRefreshing = false;
  }

  async selectFilter(collectionType: number): Promise<void> {
    const idx: number = this.indexOfFilter(collectionType);
    await this.selectFilterByIndex(idx);
  }

  async selectFilterByIndex(index: number): Promise<void> {
    if (index < 0 || index >= this.filterOptions.length) {
      return;
    }
    this.selectedFilterIndex = index;
    this.selectedFilterType = this.filterOptions[index].code;
    AppSessionStore.getInstance().setBarsHidden(false);
    const session: AppSessionStore = AppSessionStore.getInstance();
    if (!session.isLoggedIn || session.currentUser.username.length === 0) {
      return;
    }
    const st: ProgressFilterState = this.stateAt(index);
    if (!st.initialized || (st.cards.length === 0 && !st.isLoading && st.errorMessage.length === 0)) {
      await this.loadCloudProgress(session, st, false);
    }
  }

  async loadProgress(silent: boolean): Promise<void> {
    const session: AppSessionStore = AppSessionStore.getInstance();
    const userKey: string = session.isLoggedIn ? session.currentUser.username : '';
    if (userKey !== this.lastLoggedInUser) {
      this.lastLoggedInUser = userKey;
      this.resetCloudStates();
    }
    this.lastLoadedVersion = session.progressVersion;

    if (session.isLoggedIn && session.currentUser.username.length > 0) {
      await this.loadCloudProgress(session, this.stateAt(this.selectedFilterIndex), silent);
    } else {
      await this.loadLocalProgress(silent);
    }
  }

  private saveCloudCache(cacheKey: string, list: ProgressSubjectCardVM[]): void {
    const raw: CachedProgressCard[] = [];
    for (let i: number = 0; i < list.length; i++) {
      const c: ProgressSubjectCardVM = list[i];
      const eps: EpisodeItem[] = [];
      for (let j: number = 0; j < c.episodes.length; j++) {
        eps.push(c.episodes[j]);
      }
      raw.push({
        subjectId: c.subjectId,
        subjectType: c.subjectType,
        title: c.title,
        subTitle: c.subTitle,
        coverUrl: c.coverUrl,
        totalEpisodes: c.totalEpisodes,
        watchedCount: c.watchedCount,
        episodes: eps
      });
    }
    BangumiRepository.saveCachedJson<CachedProgressCard[]>(cacheKey, raw);
  }

  private async hydrateCloudCacheAsync(cacheKey: string): Promise<ProgressSubjectCardVM[]> {
    const cached: CachedProgressCard[] | null = await BangumiRepository.loadCachedJsonAsync<CachedProgressCard[]>(cacheKey);
    if (cached === null || cached.length === 0) {
      return [];
    }
    const list: ProgressSubjectCardVM[] = [];
    for (let i: number = 0; i < cached.length; i++) {
      const r: CachedProgressCard = cached[i];
      const vm: ProgressSubjectCardVM = new ProgressSubjectCardVM();
      vm.subjectId = r.subjectId;
      vm.subjectType = r.subjectType;
      vm.title = r.title;
      vm.subTitle = r.subTitle;
      vm.coverUrl = r.coverUrl;
      vm.totalEpisodes = r.totalEpisodes;
      vm.watchedCount = r.watchedCount;
      vm.isCloud = true;
      const eps: EpisodeItem[] = [];
      if (Array.isArray(r.episodes)) {
        for (let j: number = 0; j < r.episodes.length; j++) {
          const re: EpisodeItem = r.episodes[j];
          const ep: EpisodeItem = new EpisodeItem();
          ep.id = re.id ?? 0;
          ep.subjectId = re.subjectId ?? vm.subjectId;
          ep.epType = re.epType ?? 0;
          ep.sort = re.sort ?? 0;
          ep.epNumber = re.epNumber ?? 0;
          ep.name = re.name ?? '';
          ep.nameCn = re.nameCn ?? '';
          ep.airDate = re.airDate ?? '';
          ep.duration = re.duration ?? '';
          ep.commentCount = re.commentCount ?? 0;
          ep.desc = re.desc ?? '';
          ep.userStatus = re.userStatus ?? 0;
          eps.push(ep);
        }
      }
      vm.episodes = eps;
      list.push(vm);
    }
    return list;
  }

  private async loadCloudProgress(
    session: AppSessionStore,
    state: ProgressFilterState,
    silent: boolean
  ): Promise<void> {
    const cacheKey: string = `progress_cloud_${session.currentUser.username}_${state.filterType}`;
    const reqVersion: number = this.nextRequestVersion(cacheKey);
    state.initialized = true;
    state.errorMessage = '';

    if (!silent) {
      if (state.cards.length === 0) {
        const cachedList: ProgressSubjectCardVM[] = await this.hydrateCloudCacheAsync(cacheKey);
        if (cachedList.length > 0) {
          state.cards = cachedList;
          state.isLoading = false;
        } else {
          state.isLoading = true;
        }
      }
    }

    const res: RepoResponse<PagedResult<UserCollectionItem>> = await BangumiRepository.fetchUserCollections(
      session.currentUser.username,
      SubjectTypeCode.ANIME,
      state.filterType,
      session.accessToken,
      20,
      0
    );
    if (!this.isLatestRequest(cacheKey, reqVersion)) {
      return;
    }
    if (!res.ok) {
      if (state.cards.length === 0) {
        state.errorMessage = res.errorMessage;
      }
      state.isLoading = false;
      return;
    }

    const list: ProgressSubjectCardVM[] = [];
    for (let i: number = 0; i < res.data.items.length; i++) {
      const col: UserCollectionItem = res.data.items[i];
      const vm: ProgressSubjectCardVM = new ProgressSubjectCardVM();
      vm.subjectId = col.subjectId;
      vm.subjectType = col.subjectType;
      vm.title = col.displayTitle();
      vm.subTitle = col.subjectName;
      vm.coverUrl = col.coverUrl;
      vm.totalEpisodes = col.totalEpisodes;
      vm.watchedCount = col.epStatus;
      vm.isCloud = true;
      list.push(vm);
    }
    state.cards = list;
    state.isLoading = false;

    const maxEpFetch: number = Math.min(list.length, 8);
    const tasks: Promise<void>[] = [];
    for (let i: number = 0; i < maxEpFetch; i++) {
      tasks.push(this.hydrateCloudEpisodes(list[i], session.accessToken));
    }
    await Promise.all(tasks);
    if (!this.isLatestRequest(cacheKey, reqVersion)) {
      return;
    }
    if (list.length > 0) {
      this.saveCloudCache(cacheKey, list);
    }
  }

  private async hydrateCloudEpisodes(card: ProgressSubjectCardVM, token: string): Promise<void> {
    const epRes: RepoResponse<EpisodeItem[]> = await BangumiRepository.fetchUserSubjectEpisodes(card.subjectId, token, 36);
    if (epRes.ok && epRes.data.length > 0) {
      card.episodes = epRes.data;
      let watched: number = 0;
      for (let i: number = 0; i < epRes.data.length; i++) {
        if (epRes.data[i].userStatus === EpisodeStatusCode.WATCHED) {
          watched++;
        }
      }
      card.watchedCount = watched;
      if (card.totalEpisodes === 0) {
        card.totalEpisodes = epRes.data.length;
      }
    }
  }

  private async loadLocalProgress(silent: boolean): Promise<void> {
    const state: ProgressFilterState = this.localState;
    const reqVersion: number = this.nextRequestVersion('progress_local');
    state.initialized = true;
    state.errorMessage = '';
    if (!silent && state.cards.length === 0) {
      state.isLoading = true;
    }

    const records: LocalTrackedRecord[] = await BangumiRepository.loadLocalTrackedAsync();
    const list: ProgressSubjectCardVM[] = [];
    for (let i: number = 0; i < records.length; i++) {
      const rec: LocalTrackedRecord = records[i];
      const vm: ProgressSubjectCardVM = new ProgressSubjectCardVM();
      vm.subjectId = rec.subjectId;
      vm.subjectType = rec.subjectType;
      vm.title = rec.nameCn.length > 0 ? rec.nameCn : rec.name;
      vm.subTitle = rec.name;
      vm.coverUrl = rec.coverUrl;
      vm.totalEpisodes = rec.totalEpisodes;
      vm.watchedCount = rec.watchedEpIds.length;
      vm.isCloud = false;
      list.push(vm);
    }
    state.cards = list;
    state.isLoading = false;

    const tasks: Promise<void>[] = [];
    for (let i: number = 0; i < list.length; i++) {
      tasks.push(this.hydrateLocalEpisodes(list[i], records[i]));
    }
    await Promise.all(tasks);
    if (!this.isLatestRequest('progress_local', reqVersion)) {
      return;
    }
  }

  private applyStatusSets(eps: EpisodeItem[], watchedSet: Set<number>, wishSet: Set<number>, dropSet: Set<number>): number {
    let watchedCount: number = 0;
    for (let i: number = 0; i < eps.length; i++) {
      const id: number = eps[i].id;
      if (watchedSet.has(id)) {
        eps[i].userStatus = EpisodeStatusCode.WATCHED;
        watchedCount++;
      } else if (wishSet.has(id)) {
        eps[i].userStatus = EpisodeStatusCode.WISH;
      } else if (dropSet.has(id)) {
        eps[i].userStatus = EpisodeStatusCode.DROPPED;
      } else {
        eps[i].userStatus = EpisodeStatusCode.NOT_COLLECTED;
      }
    }
    return watchedCount;
  }

  private async hydrateLocalEpisodes(card: ProgressSubjectCardVM, rec: LocalTrackedRecord): Promise<void> {
    const watchedSet: Set<number> = new Set<number>(rec.watchedEpIds);
    const wishSet: Set<number> = new Set<number>(rec.wishEpIds);
    const dropSet: Set<number> = new Set<number>(rec.droppedEpIds);
    const epRes: RepoResponse<EpisodeItem[]> = await BangumiRepository.fetchSubjectEpisodes(card.subjectId, 24, 0);
    if (epRes.ok && epRes.data.length > 0) {
      const eps: EpisodeItem[] = epRes.data;
      card.watchedCount = this.applyStatusSets(eps, watchedSet, wishSet, dropSet);
      card.episodes = eps;
      card.totalEpisodes = eps.length;
    } else {
      const fallbackCount: number = card.totalEpisodes > 0 ? Math.min(card.totalEpisodes, 12) : 12;
      const eps: EpisodeItem[] = [];
      for (let idx: number = 1; idx <= fallbackCount; idx++) {
        const ep: EpisodeItem = new EpisodeItem();
        ep.id = card.subjectId * 1000 + idx;
        ep.subjectId = card.subjectId;
        ep.sort = idx;
        ep.epNumber = idx;
        ep.nameCn = `第 ${idx} 话`;
        eps.push(ep);
      }
      card.watchedCount = this.applyStatusSets(eps, watchedSet, wishSet, dropSet);
      card.episodes = eps;
    }
  }

  async importTodayPopularAnime(): Promise<string> {
    this.localState.isLoading = true;
    const calRes: RepoResponse<CalendarDayGroup[]> = await BangumiRepository.fetchCalendar();
    if (!calRes.ok || calRes.data.length === 0) {
      this.localState.isLoading = false;
      return calRes.errorMessage.length > 0 ? calRes.errorMessage : '获取今日放送失败';
    }
    const jsDay: number = new Date().getDay();
    const todayId: number = jsDay === 0 ? 7 : jsDay;
    let targetItems: SubjectItem[] = calRes.data[0].items;
    for (let i: number = 0; i < calRes.data.length; i++) {
      if (calRes.data[i].weekdayId === todayId && calRes.data[i].items.length > 0) {
        targetItems = calRes.data[i].items;
        break;
      }
    }
    const pickCount: number = Math.min(targetItems.length, 3);
    for (let i: number = 0; i < pickCount; i++) {
      await BangumiRepository.addOrUpdateLocalTracked(targetItems[i], [], [], []);
    }
    AppSessionStore.getInstance().notifyProgressChanged();
    await this.loadLocalProgress(false);
    return `已加入 ${pickCount} 部今日放送番剧到本地追番`;
  }

  async toggleEpisode(card: ProgressSubjectCardVM, ep: EpisodeItem): Promise<string> {
    const nextStatus: number = ep.userStatus === EpisodeStatusCode.WATCHED
      ? EpisodeStatusCode.NOT_COLLECTED
      : EpisodeStatusCode.WATCHED;
    return this.setEpisodeStatus(card, ep, nextStatus);
  }

  async watchNextEpisode(card: ProgressSubjectCardVM): Promise<string> {
    const nextEp: EpisodeItem | null = card.nextUnwatchedEpisode();
    if (nextEp === null) {
      return '当前已加载的章节均已看完';
    }
    return this.setEpisodeStatus(card, nextEp, EpisodeStatusCode.WATCHED);
  }

  private async persistLocalCard(card: ProgressSubjectCardVM): Promise<void> {
    const watchedIds: number[] = [];
    const wishIds: number[] = [];
    const droppedIds: number[] = [];
    for (let i: number = 0; i < card.episodes.length; i++) {
      const item: EpisodeItem = card.episodes[i];
      if (item.userStatus === EpisodeStatusCode.WATCHED) {
        watchedIds.push(item.id);
      } else if (item.userStatus === EpisodeStatusCode.WISH) {
        wishIds.push(item.id);
      } else if (item.userStatus === EpisodeStatusCode.DROPPED) {
        droppedIds.push(item.id);
      }
    }
    const subjectStub: SubjectItem = new SubjectItem();
    subjectStub.id = card.subjectId;
    subjectStub.subjectType = card.subjectType;
    subjectStub.name = card.subTitle;
    subjectStub.nameCn = card.title;
    subjectStub.coverUrl = card.coverUrl;
    subjectStub.totalEpisodes = card.totalEpisodes;
    await BangumiRepository.addOrUpdateLocalTracked(subjectStub, watchedIds, wishIds, droppedIds);
  }

  async setEpisodeStatus(card: ProgressSubjectCardVM, ep: EpisodeItem, nextStatus: number): Promise<string> {
    if (card.isSyncing) {
      return '';
    }
    const prevStatus: number = ep.userStatus;
    card.isSyncing = true;

    const updatedList: EpisodeItem[] = [];
    let watchedCount: number = 0;
    for (let i: number = 0; i < card.episodes.length; i++) {
      const item: EpisodeItem = card.episodes[i];
      if (item.id === ep.id) {
        item.userStatus = nextStatus;
      }
      if (item.userStatus === EpisodeStatusCode.WATCHED) {
        watchedCount++;
      }
      updatedList.push(item);
    }
    card.episodes = updatedList;
    card.watchedCount = watchedCount;

    if (card.isCloud) {
      const token: string = AppSessionStore.getInstance().accessToken;
      const syncRes: RepoResponse<boolean> = await BangumiRepository.updateUserEpisodeStatus(ep.id, nextStatus, token);
      card.isSyncing = false;
      if (!syncRes.ok) {
        ep.userStatus = prevStatus;
        let rollbackCount: number = 0;
        const rollbackList: EpisodeItem[] = [];
        for (let i: number = 0; i < card.episodes.length; i++) {
          if (card.episodes[i].userStatus === EpisodeStatusCode.WATCHED) {
            rollbackCount++;
          }
          rollbackList.push(card.episodes[i]);
        }
        card.episodes = rollbackList;
        card.watchedCount = rollbackCount;
        return syncRes.errorMessage.length > 0 ? syncRes.errorMessage : '进度同步失败';
      }
      return `已同步：第 ${ep.displayNumber()} 话 → ${EpisodeStatusCode.label(nextStatus)}`;
    } else {
      await this.persistLocalCard(card);
      card.isSyncing = false;
      return `第 ${ep.displayNumber()} 话已设为「${EpisodeStatusCode.label(nextStatus)}」（本地）`;
    }
  }

  async watchUpToEpisode(card: ProgressSubjectCardVM, targetEp: EpisodeItem): Promise<string> {
    if (card.isSyncing) {
      return '';
    }
    const prevSnapshot: number[] = [];
    const targetIds: number[] = [];
    const updatedList: EpisodeItem[] = [];
    let watchedCount: number = 0;

    for (let i: number = 0; i < card.episodes.length; i++) {
      const item: EpisodeItem = card.episodes[i];
      prevSnapshot.push(item.userStatus);
      if (item.sort <= targetEp.sort && item.userStatus !== EpisodeStatusCode.WATCHED) {
        item.userStatus = EpisodeStatusCode.WATCHED;
        targetIds.push(item.id);
      }
      if (item.userStatus === EpisodeStatusCode.WATCHED) {
        watchedCount++;
      }
      updatedList.push(item);
    }

    if (targetIds.length === 0) {
      return `第 ${targetEp.displayNumber()} 话及之前均已看过`;
    }

    card.isSyncing = true;
    card.episodes = updatedList;
    card.watchedCount = watchedCount;

    if (card.isCloud) {
      const token: string = AppSessionStore.getInstance().accessToken;
      const syncRes: RepoResponse<boolean> = await BangumiRepository.batchUpdateUserEpisodes(
        card.subjectId,
        targetIds,
        EpisodeStatusCode.WATCHED,
        token
      );
      card.isSyncing = false;
      if (!syncRes.ok) {
        let rollbackCount: number = 0;
        const rollbackList: EpisodeItem[] = [];
        for (let i: number = 0; i < card.episodes.length; i++) {
          card.episodes[i].userStatus = prevSnapshot[i];
          if (prevSnapshot[i] === EpisodeStatusCode.WATCHED) {
            rollbackCount++;
          }
          rollbackList.push(card.episodes[i]);
        }
        card.episodes = rollbackList;
        card.watchedCount = rollbackCount;
        return syncRes.errorMessage.length > 0 ? syncRes.errorMessage : '批量同步失败';
      }
      return `已批量看到第 ${targetEp.displayNumber()} 话（共更新 ${targetIds.length} 话）`;
    } else {
      await this.persistLocalCard(card);
      card.isSyncing = false;
      return `已看到第 ${targetEp.displayNumber()} 话（本地更新 ${targetIds.length} 话）`;
    }
  }

  async removeLocalCard(subjectId: number): Promise<void> {
    await BangumiRepository.removeLocalTracked(subjectId);
    AppSessionStore.getInstance().notifyProgressChanged();
    await this.loadLocalProgress(false);
  }
}
