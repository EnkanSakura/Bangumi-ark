import { EpisodeDiscussionData, EpisodeItem, TopicReplyItem } from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';

@ObservedV2
export class EpisodeDetailViewModel {
  @Trace isLoading: boolean = false;
  @Trace errorMessage: string = '';
  @Trace episode: EpisodeItem = new EpisodeItem();
  @Trace replies: TopicReplyItem[] = [];
  @Trace webUrl: string = '';

  private static hydrateEpisode(raw: EpisodeItem): EpisodeItem {
    const ep: EpisodeItem = new EpisodeItem();
    ep.id = raw.id ?? 0;
    ep.subjectId = raw.subjectId ?? 0;
    ep.epType = raw.epType ?? 0;
    ep.sort = raw.sort ?? 0;
    ep.epNumber = raw.epNumber ?? 0;
    ep.name = raw.name ?? '';
    ep.nameCn = raw.nameCn ?? '';
    ep.airDate = raw.airDate ?? '';
    ep.duration = raw.duration ?? '';
    ep.commentCount = raw.commentCount ?? 0;
    ep.desc = raw.desc ?? '';
    ep.userStatus = raw.userStatus ?? 0;
    return ep;
  }

  async load(episodeId: number, epTitleHint: string): Promise<void> {
    this.errorMessage = '';
    const cacheKey: string = `ep_detail_${episodeId}`;
    const cached: EpisodeDiscussionData | null = await BangumiRepository.loadCachedJsonAsync<EpisodeDiscussionData>(cacheKey);
    if (cached !== null) {
      if (cached.episode !== undefined) {
        this.episode = EpisodeDetailViewModel.hydrateEpisode(cached.episode);
      }
      if (Array.isArray(cached.replies)) {
        this.replies = cached.replies;
      }
      if (typeof cached.webUrl === 'string') {
        this.webUrl = cached.webUrl;
      }
    } else if (epTitleHint.length > 0 && this.episode.nameCn.length === 0) {
      this.episode.id = episodeId;
      this.episode.nameCn = epTitleHint;
    }

    this.isLoading = this.replies.length === 0 && this.episode.desc.length === 0;
    const res: RepoResponse<EpisodeDiscussionData> = await BangumiRepository.fetchEpisodeDiscussion(episodeId);
    if (res.ok) {
      this.episode = res.data.episode;
      this.replies = res.data.replies;
      this.webUrl = res.data.webUrl;
      BangumiRepository.saveCachedJson<EpisodeDiscussionData>(cacheKey, res.data);
    } else if (this.replies.length === 0 && this.episode.desc.length === 0) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
  }
}
