import { TopicDetailData } from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { AppSessionStore } from './AppSessionStore';

@ObservedV2
export class TopicDetailViewModel {
  @Trace isLoading: boolean = false;
  @Trace errorMessage: string = '';
  @Trace detail: TopicDetailData = new TopicDetailData();

  async load(topicType: string, topicId: string, titleHint: string, sourceHint: string, webUrl: string): Promise<void> {
    this.errorMessage = '';
    const cacheKey: string = `topic_detail_${topicType}_${topicId}`;
    const cached: TopicDetailData | null = await BangumiRepository.loadCachedJsonAsync<TopicDetailData>(cacheKey);
    const hasCachedBody: boolean = cached !== null &&
      ((cached.content ?? '').length > 0 || (cached.contentHtml ?? '').length > 0 || (cached.replies ?? []).length > 0);
    if (hasCachedBody && cached !== null) {
      this.detail = cached;
      if (this.detail.title.length === 0) {
        this.detail.title = titleHint;
      }
      if (this.detail.groupName.length === 0) {
        this.detail.groupName = sourceHint;
      }
    } else {
      const placeholder: TopicDetailData = new TopicDetailData();
      placeholder.topicType = topicType;
      placeholder.topicId = topicId;
      placeholder.title = titleHint;
      placeholder.groupName = sourceHint;
      placeholder.webUrl = webUrl;
      this.detail = placeholder;
    }

    const hasBody: boolean = this.detail.content.length > 0 || (this.detail.contentHtml ?? '').length > 0;
    this.isLoading = !hasBody && this.detail.replies.length === 0;
    const cookie: string = AppSessionStore.getInstance().webCookie;
    const res: RepoResponse<TopicDetailData | null> = await BangumiRepository.fetchTopicDetail(topicType, topicId, cookie);
    if (res.ok && res.data !== null) {
      if (res.data.title.length === 0) {
        res.data.title = titleHint;
      }
      if (res.data.groupName.length === 0) {
        res.data.groupName = sourceHint;
      }
      this.detail = res.data;
      BangumiRepository.saveCachedJson<TopicDetailData>(cacheKey, res.data);
    } else if (!hasBody && this.detail.replies.length === 0) {
      this.errorMessage = res.errorMessage;
    }
    this.isLoading = false;
  }
}
