import { FilterOption } from '../common/Constants';
import { RakuenTopicItem } from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { AppSessionStore } from './AppSessionStore';

@ObservedV2
export class RakuenViewModel {
  @Trace isLoading: boolean = false;
  @Trace isRefreshing: boolean = false;
  @Trace errorMessage: string = '';
  @Trace selectedChannel: string = 'all';
  @Trace filterKeyword: string = '';
  @Trace allTopics: RakuenTopicItem[] = [];

  readonly channelOptions: FilterOption[] = [
    new FilterOption('all', '全部'),
    new FilterOption('group', '小组'),
    new FilterOption('subject', '条目'),
    new FilterOption('ep', '章节'),
    new FilterOption('mono', '人物')
  ];

  private hasInitialized: boolean = false;

  @Computed
  get visibleTopics(): RakuenTopicItem[] {
    const settings = AppSessionStore.getInstance().settings;
    const kw: string = this.filterKeyword.trim().toLowerCase();
    const filtered: RakuenTopicItem[] = [];
    for (let i: number = 0; i < this.allTopics.length; i++) {
      const t: RakuenTopicItem = this.allTopics[i];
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
    this.selectedChannel = AppSessionStore.getInstance().settings.defaultRakuenFilter;
    await this.loadTopics(false);
  }

  async refresh(): Promise<void> {
    this.isRefreshing = true;
    await this.loadTopics(true);
    this.isRefreshing = false;
  }

  async selectChannel(channelKey: string): Promise<void> {
    if (this.selectedChannel === channelKey && this.allTopics.length > 0) {
      return;
    }
    this.selectedChannel = channelKey;
    await this.loadTopics(false);
  }

  updateKeyword(kw: string): void {
    this.filterKeyword = kw;
  }

  async loadTopics(silent: boolean): Promise<void> {
    const cacheKey: string = `rakuen_${this.selectedChannel}`;
    if (!silent) {
      const cached: RakuenTopicItem[] | null = BangumiRepository.loadCachedJson<RakuenTopicItem[]>(cacheKey);
      if (cached !== null && cached.length > 0) {
        this.allTopics = cached;
      } else {
        this.isLoading = true;
      }
    }
    this.errorMessage = '';
    const res: RepoResponse<RakuenTopicItem[]> = await BangumiRepository.fetchRakuenTopics(this.selectedChannel);
    if (res.ok) {
      this.allTopics = res.data;
      if (res.data.length > 0) {
        BangumiRepository.saveCachedJson<RakuenTopicItem[]>(cacheKey, res.data);
      }
    } else if (this.allTopics.length === 0) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
  }
}