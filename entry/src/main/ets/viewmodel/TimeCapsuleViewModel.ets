import {
  CAPSULE_CATEGORY_OPTIONS,
  CapsuleCategoryOption,
  CapsuleScope,
  TimelineActorHint,
  TimelineEventItem,
  TimelinePageData,
  normalizeCapsuleCategory
} from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { ResponseCacheStore } from '../utils/ResponseCacheStore';
import { AppSessionStore } from './AppSessionStore';

interface CachedTimelinePageRaw {
  items?: TimelineEventItem[];
  currentPage?: number;
  totalPages?: number;
  hasMore?: boolean;
}

@ObservedV2
export class CapsuleFeedState {
  readonly key: string;
  readonly scope: CapsuleScope;
  @Trace items: TimelineEventItem[] = [];
  @Trace isLoading: boolean = false;
  @Trace isRefreshing: boolean = false;
  @Trace isLoadingMore: boolean = false;
  @Trace errorMessage: string = '';
  @Trace loadMoreError: string = '';
  @Trace currentPage: number = 1;
  @Trace totalPages: number = 1;
  @Trace hasMore: boolean = false;
  @Trace initialized: boolean = false;
  @Trace needsLogin: boolean = false;
  @Trace authReason: string = '';

  constructor(key: string, scope: CapsuleScope) {
    this.key = key;
    this.scope = scope;
  }
}

@ObservedV2
export class TimeCapsuleViewModel {
  readonly categoryOptions: CapsuleCategoryOption[] = CAPSULE_CATEGORY_OPTIONS;

  @Trace scope: CapsuleScope = 'all';
  @Trace selectedCategory: string = 'all';
  @Trace selectedCategoryIndex: number = 0;

  private readonly allStates: CapsuleFeedState[] = TimeCapsuleViewModel.createStates('all');
  private readonly friendsStates: CapsuleFeedState[] = TimeCapsuleViewModel.createStates('friends');
  private readonly selfStates: CapsuleFeedState[] = TimeCapsuleViewModel.createStates('self');
  private readonly requestVersions: Map<string, number> = new Map<string, number>();
  private hasInitialized: boolean = false;

  private static createStates(scope: CapsuleScope): CapsuleFeedState[] {
    const out: CapsuleFeedState[] = [];
    for (let i: number = 0; i < CAPSULE_CATEGORY_OPTIONS.length; i++) {
      out.push(new CapsuleFeedState(CAPSULE_CATEGORY_OPTIONS[i].key, scope));
    }
    return out;
  }

  private hasValidWebCookie(): boolean {
    const session: AppSessionStore = AppSessionStore.getInstance();
    return session.hasWebCookie && session.webCookie.trim().length > 0;
  }

  private hasSelfIdentity(): boolean {
    const session: AppSessionStore = AppSessionStore.getInstance();
    return session.currentUser.username.trim().length > 0;
  }

  private selfActorHint(): TimelineActorHint {
    const session: AppSessionStore = AppSessionStore.getInstance();
    const actor: TimelineActorHint = {
      id: session.currentUser.username.trim(),
      name: session.currentUser.displayName(),
      avatar: session.currentUser.avatarUrl
    };
    return actor;
  }

  private cacheKeyFor(scope: CapsuleScope, categoryKey: string): string {
    return `capsule_${scope}_${normalizeCapsuleCategory(categoryKey)}`;
  }

  private nextRequestVersion(cacheKey: string): number {
    const next: number = (this.requestVersions.get(cacheKey) ?? 0) + 1;
    this.requestVersions.set(cacheKey, next);
    return next;
  }

  private isLatestRequest(cacheKey: string, version: number): boolean {
    return (this.requestVersions.get(cacheKey) ?? 0) === version;
  }

  indexOfCategory(categoryKey: string): number {
    const norm: string = normalizeCapsuleCategory(categoryKey);
    for (let i: number = 0; i < this.categoryOptions.length; i++) {
      if (this.categoryOptions[i].key === norm) {
        return i;
      }
    }
    return 0;
  }

  stateAt(scope: CapsuleScope, index: number): CapsuleFeedState {
    let list: CapsuleFeedState[] = this.allStates;
    if (scope === 'friends') {
      list = this.friendsStates;
    } else if (scope === 'self') {
      list = this.selfStates;
    }
    if (index >= 0 && index < list.length) {
      return list[index];
    }
    return list[0];
  }

  stateFor(scope: CapsuleScope, categoryKey: string): CapsuleFeedState {
    return this.stateAt(scope, this.indexOfCategory(categoryKey));
  }

  activeState(): CapsuleFeedState {
    return this.stateAt(this.scope, this.selectedCategoryIndex);
  }

  private resetStateForAuth(state: CapsuleFeedState, reason: string, message: string = ''): void {
    state.items = [];
    state.isLoading = false;
    state.isRefreshing = false;
    state.isLoadingMore = false;
    state.errorMessage = message;
    state.loadMoreError = '';
    state.currentPage = 1;
    state.totalPages = 1;
    state.hasMore = false;
    state.needsLogin = true;
    state.authReason = reason;
    state.initialized = true;
  }

  private async hydrateFromCacheAsync(scope: CapsuleScope, state: CapsuleFeedState): Promise<void> {
    if (state.items.length > 0) {
      return;
    }
    const cached: TimelinePageData | null = await this.loadCachedPageAsync(this.cacheKeyFor(scope, state.key));
    if (cached !== null && cached.items.length > 0) {
      state.items = cached.items;
      state.currentPage = cached.currentPage;
      state.totalPages = cached.totalPages;
      state.hasMore = scope === 'all' ? false : cached.hasMore;
    }
  }

  private async loadCachedPageAsync(cacheKey: string): Promise<TimelinePageData | null> {
    const rawText: string = await ResponseCacheStore.getTextAsync(cacheKey);
    if (rawText.length === 0) {
      return null;
    }
    const trimmed: string = rawText.trim();
    if (trimmed.length === 0) {
      return null;
    }
    try {
      if (trimmed.startsWith('[')) {
        const legacyItems: TimelineEventItem[] = JSON.parse(trimmed) as TimelineEventItem[];
        if (Array.isArray(legacyItems) && legacyItems.length > 0) {
          const legacyPage: TimelinePageData = new TimelinePageData();
          legacyPage.items = legacyItems;
          legacyPage.currentPage = 1;
          legacyPage.totalPages = 1;
          legacyPage.hasMore = false;
          return legacyPage;
        }
        return null;
      }
      const rawObj: CachedTimelinePageRaw = JSON.parse(trimmed) as CachedTimelinePageRaw;
      if (rawObj.items !== undefined && Array.isArray(rawObj.items) && rawObj.items.length > 0) {
        const pageData: TimelinePageData = new TimelinePageData();
        pageData.items = rawObj.items;
        const cp: number = rawObj.currentPage ?? 1;
        pageData.currentPage = cp >= 1 ? cp : 1;
        const tp: number = rawObj.totalPages ?? pageData.currentPage;
        pageData.totalPages = tp >= pageData.currentPage ? tp : pageData.currentPage;
        pageData.hasMore = rawObj.hasMore ?? false;
        return pageData;
      }
    } catch (e) {
      return null;
    }
    return null;
  }

  private saveCachedPage(cacheKey: string, state: CapsuleFeedState): void {
    if (state.items.length === 0) {
      return;
    }
    const payload: TimelinePageData = new TimelinePageData();
    payload.items = state.items;
    payload.currentPage = state.currentPage;
    payload.totalPages = state.totalPages;
    payload.hasMore = state.scope === 'all' ? false : state.hasMore;
    BangumiRepository.saveCachedJson<TimelinePageData>(cacheKey, payload);
  }

  private mergeUniqueItems(existing: TimelineEventItem[], incoming: TimelineEventItem[]): TimelineEventItem[] {
    const seen: Set<string> = new Set<string>();
    const out: TimelineEventItem[] = [];
    for (let i: number = 0; i < existing.length; i++) {
      const item: TimelineEventItem = existing[i];
      if (!seen.has(item.id)) {
        seen.add(item.id);
        out.push(item);
      }
    }
    for (let i: number = 0; i < incoming.length; i++) {
      const item: TimelineEventItem = incoming[i];
      if (!seen.has(item.id)) {
        seen.add(item.id);
        out.push(item);
      }
    }
    return out;
  }

  private checkScopeAuth(scope: CapsuleScope, state: CapsuleFeedState): boolean {
    if (scope === 'friends' && !this.hasValidWebCookie()) {
      this.resetStateForAuth(state, 'cookie');
      return false;
    }
    if (scope === 'self' && !this.hasSelfIdentity()) {
      this.resetStateForAuth(state, 'token');
      return false;
    }
    return true;
  }

  async ensureLoaded(): Promise<void> {
    if (this.hasInitialized) {
      return;
    }
    this.hasInitialized = true;
    const initialCat: string = normalizeCapsuleCategory(AppSessionStore.getInstance().settings.defaultCapsuleType);
    this.selectedCategory = initialCat;
    this.selectedCategoryIndex = this.indexOfCategory(initialCat);
    await this.loadFeed(this.scope, initialCat, false);
  }

  async selectCategory(categoryKey: string): Promise<void> {
    const norm: string = normalizeCapsuleCategory(categoryKey);
    const idx: number = this.indexOfCategory(norm);
    this.selectedCategory = norm;
    this.selectedCategoryIndex = idx;
    AppSessionStore.getInstance().setBarsHidden(false);
    const state: CapsuleFeedState = this.stateAt(this.scope, idx);
    if (!this.checkScopeAuth(this.scope, state)) {
      return;
    }
    if (!state.initialized || (state.items.length === 0 && !state.isLoading && state.errorMessage.length === 0)) {
      await this.loadFeed(this.scope, norm, false);
    }
  }

  async selectCategoryByIndex(index: number): Promise<void> {
    if (index < 0 || index >= this.categoryOptions.length) {
      return;
    }
    await this.selectCategory(this.categoryOptions[index].key);
  }

  async selectScope(nextScope: CapsuleScope): Promise<void> {
    if (this.scope === nextScope) {
      return;
    }
    this.scope = nextScope;
    AppSessionStore.getInstance().setBarsHidden(false);
    const state: CapsuleFeedState = this.activeState();
    if (!this.checkScopeAuth(nextScope, state)) {
      return;
    }
    if (state.needsLogin) {
      state.needsLogin = false;
      state.authReason = '';
      state.initialized = false;
    }
    if (!state.initialized || (state.items.length === 0 && !state.isLoading && state.errorMessage.length === 0)) {
      await this.loadFeed(nextScope, this.selectedCategory, false);
    }
  }

  async onAuthStateChanged(): Promise<void> {
    const hasCookie: boolean = this.hasValidWebCookie();
    for (let i: number = 0; i < this.friendsStates.length; i++) {
      const st: CapsuleFeedState = this.friendsStates[i];
      if (!hasCookie) {
        this.resetStateForAuth(st, 'cookie');
      } else if (st.needsLogin) {
        st.needsLogin = false;
        st.authReason = '';
        st.errorMessage = '';
        st.initialized = false;
      }
    }

    const hasSelf: boolean = this.hasSelfIdentity();
    for (let i: number = 0; i < this.selfStates.length; i++) {
      const st: CapsuleFeedState = this.selfStates[i];
      if (!hasSelf) {
        this.resetStateForAuth(st, 'token');
      } else if (st.needsLogin) {
        st.needsLogin = false;
        st.authReason = '';
        st.errorMessage = '';
        st.initialized = false;
      }
    }

    if (!this.hasInitialized) {
      return;
    }
    if (this.scope === 'friends' && hasCookie) {
      const cur: CapsuleFeedState = this.activeState();
      if (!cur.initialized) {
        await this.loadFeed('friends', this.selectedCategory, false);
      }
    } else if (this.scope === 'self' && hasSelf) {
      const cur: CapsuleFeedState = this.activeState();
      if (!cur.initialized) {
        await this.loadFeed('self', this.selectedCategory, false);
      }
    }
  }

  async refresh(categoryKey: string = this.selectedCategory): Promise<void> {
    const norm: string = normalizeCapsuleCategory(categoryKey);
    const state: CapsuleFeedState = this.stateFor(this.scope, norm);
    if (!this.checkScopeAuth(this.scope, state)) {
      return;
    }
    state.isRefreshing = true;
    await this.loadFeed(this.scope, norm, true);
    state.isRefreshing = false;
  }

  async loadFeed(scope: CapsuleScope, categoryKey: string, silent: boolean): Promise<void> {
    const norm: string = normalizeCapsuleCategory(categoryKey);
    const state: CapsuleFeedState = this.stateFor(scope, norm);
    const cacheKey: string = this.cacheKeyFor(scope, norm);

    if (!this.checkScopeAuth(scope, state)) {
      return;
    }

    state.needsLogin = false;
    state.authReason = '';
    state.initialized = true;
    state.loadMoreError = '';

    if (!silent) {
      await this.hydrateFromCacheAsync(scope, state);
      if (state.items.length === 0) {
        state.isLoading = true;
      }
    }
    state.errorMessage = '';

    const reqVersion: number = this.nextRequestVersion(cacheKey);
    const session: AppSessionStore = AppSessionStore.getInstance();
    const cookie: string = (scope === 'friends' || scope === 'self') ? session.webCookie : '';
    const selfHandle: string = scope === 'self' ? session.currentUser.username.trim() : '';
    const actor: TimelineActorHint | undefined = scope === 'self' ? this.selfActorHint() : undefined;
    const res: RepoResponse<TimelinePageData> = await BangumiRepository.fetchTimeline(
      norm,
      scope,
      1,
      cookie,
      selfHandle,
      actor
    );
    if (!this.isLatestRequest(cacheKey, reqVersion)) {
      return;
    }

    if (res.ok) {
      state.items = res.data.items;
      state.currentPage = res.data.currentPage >= 1 ? res.data.currentPage : 1;
      state.totalPages = res.data.totalPages >= state.currentPage ? res.data.totalPages : state.currentPage;
      state.hasMore = scope === 'all' ? false : res.data.hasMore;
      state.isLoadingMore = false;
      state.errorMessage = '';
      if (res.data.items.length > 0) {
        this.saveCachedPage(cacheKey, state);
      }
    } else if (res.statusCode === 401 && scope === 'friends') {
      this.resetStateForAuth(
        state,
        'cookie',
        res.errorMessage.length > 0 ? res.errorMessage : '网页登录态已失效，请重新同步 Cookie'
      );
      return;
    } else if (res.statusCode === 401 && scope === 'self') {
      this.resetStateForAuth(
        state,
        'token',
        res.errorMessage.length > 0 ? res.errorMessage : '查看「自己」的时间胶囊需先使用 Access Token 登录'
      );
      return;
    } else if (res.statusCode === 404 && scope === 'self') {
      state.items = [];
      state.hasMore = false;
      state.errorMessage = res.errorMessage.length > 0 ? res.errorMessage : '未找到该用户的时间胶囊';
    } else if (state.items.length === 0) {
      state.errorMessage = res.errorMessage;
    }
    state.isLoading = false;
  }

  async loadMore(categoryKey: string = this.selectedCategory): Promise<void> {
    const scope: CapsuleScope = this.scope;
    const norm: string = normalizeCapsuleCategory(categoryKey);
    const state: CapsuleFeedState = this.stateFor(scope, norm);

    if (scope === 'all') {
      return;
    }
    if (!this.checkScopeAuth(scope, state)) {
      return;
    }
    if (!state.hasMore || state.isLoading || state.isLoadingMore || state.isRefreshing || state.needsLogin) {
      return;
    }

    const cacheKey: string = this.cacheKeyFor(scope, norm);
    const reqVersion: number = this.nextRequestVersion(cacheKey);
    const nextPage: number = state.currentPage + 1;
    state.isLoadingMore = true;
    state.loadMoreError = '';

    const session: AppSessionStore = AppSessionStore.getInstance();
    const cookie: string = session.webCookie;
    const selfHandle: string = scope === 'self' ? session.currentUser.username.trim() : '';
    const actor: TimelineActorHint | undefined = scope === 'self' ? this.selfActorHint() : undefined;
    const res: RepoResponse<TimelinePageData> = await BangumiRepository.fetchTimeline(
      norm,
      scope,
      nextPage,
      cookie,
      selfHandle,
      actor
    );
    if (!this.isLatestRequest(cacheKey, reqVersion)) {
      return;
    }

    if (res.ok) {
      const merged: TimelineEventItem[] = this.mergeUniqueItems(state.items, res.data.items);
      const addedCount: number = merged.length - state.items.length;
      state.items = merged;
      state.currentPage = res.data.currentPage >= nextPage ? res.data.currentPage : nextPage;
      state.totalPages = res.data.totalPages >= state.currentPage ? res.data.totalPages : state.currentPage;
      state.hasMore = addedCount > 0 && res.data.hasMore;
      state.loadMoreError = '';
      this.saveCachedPage(cacheKey, state);
    } else if (res.statusCode === 401 && scope === 'friends') {
      this.resetStateForAuth(
        state,
        'cookie',
        res.errorMessage.length > 0 ? res.errorMessage : '网页登录态已失效，请重新同步 Cookie'
      );
      return;
    } else {
      state.loadMoreError = res.errorMessage.length > 0 ? res.errorMessage : '加载更多失败';
    }
    state.isLoadingMore = false;
  }
}
