import { TopicDetailData } from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';

@ObservedV2
export class TopicDetailViewModel {
  @Trace isLoading: boolean = true;
  @Trace errorMessage: string = '';
  @Trace detail: TopicDetailData = new TopicDetailData();

  async load(topicType: string, topicId: string, titleHint: string, sourceHint: string, webUrl: string): Promise<void> {
    this.detail.topicType = topicType;
    this.detail.topicId = topicId;
    this.detail.title = titleHint;
    this.detail.groupName = sourceHint;
    this.detail.webUrl = webUrl;
    this.isLoading = true;
    this.errorMessage = '';

    const res: RepoResponse<TopicDetailData | null> = await BangumiRepository.fetchTopicDetail(topicType, topicId);
    if (res.ok && res.data !== null) {
      if (res.data.title.length === 0) {
        res.data.title = titleHint;
      }
      if (res.data.groupName.length === 0) {
        res.data.groupName = sourceHint;
      }
      this.detail = res.data;
    } else {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
  }
}
