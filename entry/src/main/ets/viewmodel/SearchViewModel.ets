import { FilterOption, SubjectTypeCode } from '../common/Constants';
import { SubjectItem } from '../model/BangumiModels';
import { BangumiRepository, PagedResult, RepoResponse } from '../model/BangumiRepository';
import { AppSessionStore } from './AppSessionStore';

@ObservedV2
export class SearchViewModel {
  @Trace keyword: string = '';
  @Trace selectedTypeCode: number = 0;
  @Trace selectedSort: string = 'match';
  @Trace isSearching: boolean = false;
  @Trace isLoadingMore: boolean = false;
  @Trace hasSearched: boolean = false;
  @Trace errorMessage: string = '';
  @Trace results: SubjectItem[] = [];
  @Trace totalCount: number = 0;
  @Trace history: string[] = [];

  readonly typeOptions: FilterOption[] = [
    new FilterOption('all', '全部', 0),
    new FilterOption('anime', '动画', SubjectTypeCode.ANIME),
    new FilterOption('book', '书籍', SubjectTypeCode.BOOK),
    new FilterOption('game', '游戏', SubjectTypeCode.GAME),
    new FilterOption('music', '音乐', SubjectTypeCode.MUSIC),
    new FilterOption('real', '三次元', SubjectTypeCode.REAL)
  ];

  readonly sortOptions: FilterOption[] = [
    new FilterOption('match', '相关度'),
    new FilterOption('rank', '排名优先'),
    new FilterOption('score', '评分优先'),
    new FilterOption('heat', '热度优先')
  ];

  readonly hotSuggestions: string[] = [
    '葬送的芙莉莲',
    '孤独摇滚',
    '命运石之门',
    '星际牛仔',
    '钢之炼金术师',
    '新世纪福音战士'
  ];

  private pageSize: number = 20;

  @Computed
  get hasMore(): boolean {
    return this.results.length < this.totalCount;
  }

  async init(): Promise<void> {
    this.history = await BangumiRepository.loadSearchHistoryAsync();
  }

  updateKeyword(value: string): void {
    this.keyword = value;
  }

  async selectType(typeCode: number): Promise<void> {
    this.selectedTypeCode = typeCode;
    if (this.hasSearched && this.keyword.trim().length > 0) {
      await this.submitSearch(true);
    }
  }

  async selectSort(sortKey: string): Promise<void> {
    this.selectedSort = sortKey;
    if (this.hasSearched && this.keyword.trim().length > 0) {
      await this.submitSearch(true);
    }
  }

  async searchByPreset(word: string): Promise<void> {
    this.keyword = word;
    await this.submitSearch(true);
  }

  async clearHistory(): Promise<void> {
    this.history = [];
    await BangumiRepository.saveSearchHistory([]);
  }

  async submitSearch(reset: boolean): Promise<void> {
    const trimmed: string = this.keyword.trim();
    if (trimmed.length === 0) {
      return;
    }
    if (reset) {
      this.isSearching = true;
      this.errorMessage = '';
      this.hasSearched = true;
      if (AppSessionStore.getInstance().settings.saveSearchHistory) {
        await this.recordHistory(trimmed);
      }
    } else {
      if (this.isLoadingMore || !this.hasMore) {
        return;
      }
      this.isLoadingMore = true;
    }

    const offset: number = reset ? 0 : this.results.length;
    const res: RepoResponse<PagedResult<SubjectItem>> = await BangumiRepository.searchSubjects(
      trimmed,
      this.selectedTypeCode,
      this.selectedSort,
      this.pageSize,
      offset
    );
    if (res.ok) {
      this.totalCount = res.data.total;
      if (reset) {
        this.results = res.data.items;
      } else {
        const merged: SubjectItem[] = this.results.slice();
        for (let i: number = 0; i < res.data.items.length; i++) {
          merged.push(res.data.items[i]);
        }
        this.results = merged;
      }
    } else {
      this.errorMessage = res.errorMessage;
    }
    this.isSearching = false;
    this.isLoadingMore = false;
  }

  private async recordHistory(term: string): Promise<void> {
    const next: string[] = [term];
    for (let i: number = 0; i < this.history.length && next.length < 10; i++) {
      if (this.history[i] !== term) {
        next.push(this.history[i]);
      }
    }
    this.history = next;
    await BangumiRepository.saveSearchHistory(next);
  }
}