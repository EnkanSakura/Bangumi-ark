import { EpisodeDiscussionData, EpisodeItem, TopicReplyItem } from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';

@ObservedV2
export class EpisodeDetailViewModel {
  @Trace isLoading: boolean = true;
  @Trace errorMessage: string = '';
  @Trace episode: EpisodeItem = new EpisodeItem();
  @Trace replies: TopicReplyItem[] = [];
  @Trace webUrl: string = '';

  async load(episodeId: number, epTitleHint: string): Promise<void> {
    this.isLoading = true;
    this.errorMessage = '';
    if (epTitleHint.length > 0 && this.episode.nameCn.length === 0) {
      this.episode.nameCn = epTitleHint;
    }
    const res: RepoResponse<EpisodeDiscussionData> = await BangumiRepository.fetchEpisodeDiscussion(episodeId);
    if (res.ok) {
      this.episode = res.data.episode;
      this.replies = res.data.replies;
      this.webUrl = res.data.webUrl;
    } else {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
  }
}