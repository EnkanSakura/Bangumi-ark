import { FilterOption } from '../common/Constants';
import { TimelineEventItem } from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { AppSessionStore } from './AppSessionStore';

@ObservedV2
export class TimeCapsuleViewModel {
  @Trace isLoading: boolean = false;
  @Trace isRefreshing: boolean = false;
  @Trace errorMessage: string = '';
  @Trace selectedCategory: string = 'all';
  @Trace events: TimelineEventItem[] = [];

  readonly filterOptions: FilterOption[] = [
    new FilterOption('all', '全站'),
    new FilterOption('say', '吐槽'),
    new FilterOption('subject', '收藏'),
    new FilterOption('progress', '进度'),
    new FilterOption('blog', '日志')
  ];

  private hasInitialized: boolean = false;

  async ensureLoaded(): Promise<void> {
    if (this.hasInitialized) {
      return;
    }
    this.hasInitialized = true;
    this.selectedCategory = AppSessionStore.getInstance().settings.defaultCapsuleType;
    await this.loadEvents(false);
  }

  async selectCategory(cat: string): Promise<void> {
    if (this.selectedCategory === cat && this.events.length > 0) {
      return;
    }
    this.selectedCategory = cat;
    await this.loadEvents(false);
  }

  async refresh(): Promise<void> {
    this.isRefreshing = true;
    await this.loadEvents(true);
    this.isRefreshing = false;
  }

  async loadEvents(silent: boolean): Promise<void> {
    const cacheKey: string = `capsule_${this.selectedCategory}`;
    if (!silent) {
      const cached: TimelineEventItem[] | null = BangumiRepository.loadCachedJson<TimelineEventItem[]>(cacheKey);
      if (cached !== null && cached.length > 0) {
        this.events = cached;
      } else {
        this.isLoading = true;
      }
    }
    this.errorMessage = '';
    const res: RepoResponse<TimelineEventItem[]> = await BangumiRepository.fetchPublicTimeline(this.selectedCategory);
    if (res.ok) {
      this.events = res.data;
      if (res.data.length > 0) {
        BangumiRepository.saveCachedJson<TimelineEventItem[]>(cacheKey, res.data);
      }
    } else if (this.events.length === 0) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
  }
}