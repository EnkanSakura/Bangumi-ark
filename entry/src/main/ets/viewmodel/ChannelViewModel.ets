import { ChannelMeta } from '../common/Constants';
import { ChannelPageData } from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { AppSessionStore } from './AppSessionStore';

@ObservedV2
export class ChannelViewModel {
  @Trace channelSlug: string = 'anime';
  @Trace channelTitle: string = '动画';
  @Trace isLoading: boolean = false;
  @Trace isRefreshing: boolean = false;
  @Trace errorMessage: string = '';
  @Trace data: ChannelPageData = new ChannelPageData();

  async load(slug: string, force: boolean = false): Promise<void> {
    const resolved: string = ChannelMeta.isValidSlug(slug) ? slug : 'anime';
    this.channelSlug = resolved;
    this.channelTitle = ChannelMeta.slugToLabel(resolved);
    if (!force && this.data.slug === resolved && (this.data.rank.length > 0 || this.data.blogs.length > 0)) {
      return;
    }
    const cacheKey: string = `channel_page_${resolved}`;
    const cached: ChannelPageData | null = await BangumiRepository.loadCachedJsonAsync<ChannelPageData>(cacheKey);
    if (cached !== null && (cached.rank.length > 0 || cached.blogs.length > 0)) {
      this.data = cached;
    } else {
      this.isLoading = true;
    }
    this.errorMessage = '';
    const session: AppSessionStore = AppSessionStore.getInstance();
    const res: RepoResponse<ChannelPageData> = await BangumiRepository.fetchChannelPage(
      resolved,
      session.webCookie,
      session.settings.channelFriendFallbackToPublic
    );
    if (res.ok) {
      this.data = res.data;
      if (res.data.rank.length > 0 || res.data.blogs.length > 0) {
        BangumiRepository.saveCachedJson<ChannelPageData>(cacheKey, res.data);
      }
    } else if (this.data.rank.length === 0 && this.data.blogs.length === 0) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
  }

  async refresh(): Promise<void> {
    this.isRefreshing = true;
    await this.load(this.channelSlug, true);
    this.isRefreshing = false;
  }
}
