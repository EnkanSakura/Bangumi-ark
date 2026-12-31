import { FilterOption } from '../common/Constants';
import { RakuenTopicItem } from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { AppSessionStore } from './AppSessionStore';

@ObservedV2
export class RakuenChannelState {
  readonly key: string;
  @Trace allTopics: RakuenTopicItem[] = [];
  @Trace isLoading: boolean = false;
  @Trace isRefreshing: boolean = false;
  @Trace errorMessage: string = '';
  @Trace initialized: boolean = false;

  constructor(key: string) {
    this.key = key;
  }
}

@ObservedV2
export class RakuenViewModel {
  @Trace selectedChannel: string = 'all';
  @Trace selectedChannelIndex: number = 0;
  @Trace filterKeyword: string = '';

  readonly channelOptions: FilterOption[] = [
    new FilterOption('all', '全部'),
    new FilterOption('group', '小组'),
    new FilterOption('subject', '条目'),
    new FilterOption('ep', '章节'),
    new FilterOption('mono', '人物')
  ];

  private readonly channelStates: RakuenChannelState[] = [
    new RakuenChannelState('all'),
    new RakuenChannelState('group'),
    new RakuenChannelState('subject'),
    new RakuenChannelState('ep'),
    new RakuenChannelState('mono')
  ];
  private readonly requestVersions: Map<string, number> = new Map<string, number>();
  private hasInitialized: boolean = false;

  private nextRequestVersion(key: string): number {
    const next: number = (this.requestVersions.get(key) ?? 0) + 1;
    this.requestVersions.set(key, next);
    return next;
  }

  private isLatestRequest(key: string, version: number): boolean {
    return (this.requestVersions.get(key) ?? 0) === version;
  }

  indexOfChannel(channelKey: string): number {
    for (let i: number = 0; i < this.channelOptions.length; i++) {
      if (this.channelOptions[i].key === channelKey) {
        return i;
      }
    }
    return 0;
  }

  stateAt(index: number): RakuenChannelState {
    if (index >= 0 && index < this.channelStates.length) {
      return this.channelStates[index];
    }
    return this.channelStates[0];
  }

  stateFor(channelKey: string): RakuenChannelState {
    return this.stateAt(this.indexOfChannel(channelKey));
  }

  visibleTopicsFor(state: RakuenChannelState): RakuenTopicItem[] {
    const settings = AppSessionStore.getInstance().settings;
    const kw: string = this.filterKeyword.trim().toLowerCase();
    const filtered: RakuenTopicItem[] = [];
    for (let i: number = 0; i < state.allTopics.length; i++) {
      const t: RakuenTopicItem = state.allTopics[i];
      if (settings.isTopicBlocked(t.title, `${t.sourceName} ${t.authorName}`)) {
        continue;
      }
      if (kw.length > 0 &&
        !t.title.toLowerCase().includes(kw) &&
        !t.sourceName.toLowerCase().includes(kw) &&
        !t.authorName.toLowerCase().includes(kw)) {
        continue;
      }
      filtered.push(t);
    }
    return filtered;
  }

  async ensureLoaded(): Promise<void> {
    if (this.hasInitialized) {
      return;
    }
    this.hasInitialized = true;
    const pref: string = AppSessionStore.getInstance().settings.defaultRakuenFilter;
    const idx: number = this.indexOfChannel(pref);
    this.selectedChannelIndex = idx;
    this.selectedChannel = this.channelOptions[idx].key;
    await this.loadTopicsFor(this.selectedChannel, false);
  }

  async refresh(channelKey: string = this.selectedChannel): Promise<void> {
    const state: RakuenChannelState = this.stateFor(channelKey);
    state.isRefreshing = true;
    await this.loadTopicsFor(state.key, true);
    state.isRefreshing = false;
  }

  async selectChannel(channelKey: string): Promise<void> {
    const idx: number = this.indexOfChannel(channelKey);
    await this.selectChannelByIndex(idx);
  }

  async selectChannelByIndex(index: number): Promise<void> {
    if (index < 0 || index >= this.channelOptions.length) {
      return;
    }
    this.selectedChannelIndex = index;
    this.selectedChannel = this.channelOptions[index].key;
    AppSessionStore.getInstance().setBarsHidden(false);
    const state: RakuenChannelState = this.stateAt(index);
    if (!state.initialized || (state.allTopics.length === 0 && !state.isLoading && state.errorMessage.length === 0)) {
      await this.loadTopicsFor(state.key, false);
    }
  }

  updateKeyword(kw: string): void {
    this.filterKeyword = kw;
  }

  async loadTopicsFor(channelKey: string, silent: boolean): Promise<void> {
    const state: RakuenChannelState = this.stateFor(channelKey);
    const cacheKey: string = `rakuen_${state.key}`;
    const reqVersion: number = this.nextRequestVersion(cacheKey);
    state.initialized = true;
    state.errorMessage = '';

    if (!silent) {
      if (state.allTopics.length === 0) {
        const cached: RakuenTopicItem[] | null = await BangumiRepository.loadCachedJsonAsync<RakuenTopicItem[]>(cacheKey);
        if (cached !== null && cached.length > 0) {
          state.allTopics = cached;
          state.isLoading = false;
        } else {
          state.isLoading = true;
        }
      }
    }

    const res: RepoResponse<RakuenTopicItem[]> = await BangumiRepository.fetchRakuenTopics(state.key);
    if (!this.isLatestRequest(cacheKey, reqVersion)) {
      return;
    }
    if (res.ok) {
      state.allTopics = res.data;
      if (res.data.length > 0) {
        BangumiRepository.saveCachedJson<RakuenTopicItem[]>(cacheKey, res.data);
      }
    } else if (state.allTopics.length === 0) {
      state.errorMessage = res.errorMessage;
    }
    state.isLoading = false;
  }
}
