import { CollectionTypeCode, EpisodeStatusCode } from '../common/Constants';
import {
  CharacterItem,
  EpisodeItem,
  LocalTrackedRecord,
  RelatedSubjectItem,
  StaffItem,
  SubjectCommentItem,
  SubjectItem,
  UserCollectionItem
} from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { AppSessionStore } from './AppSessionStore';

@ObservedV2
export class SubjectDetailViewModel {
  @Trace isLoading: boolean = true;
  @Trace isSavingCollection: boolean = false;
  @Trace errorMessage: string = '';

  @Trace subject: SubjectItem = new SubjectItem();
  @Trace episodes: EpisodeItem[] = [];
  @Trace characters: CharacterItem[] = [];
  @Trace staffList: StaffItem[] = [];
  @Trace relations: RelatedSubjectItem[] = [];
  @Trace comments: SubjectCommentItem[] = [];

  @Trace userCollectionType: number = CollectionTypeCode.NONE;
  @Trace userRate: number = 0;
  @Trace userComment: string = '';
  @Trace isLocallyTracked: boolean = false;
  @Trace summaryExpanded: boolean = false;
  @Trace staffExpanded: boolean = false;

  private subjectId: number = 0;

  @Computed
  get visibleStaff(): StaffItem[] {
    if (this.staffExpanded || this.staffList.length <= 8) {
      return this.staffList;
    }
    return this.staffList.slice(0, 8);
  }

  async load(subjectId: number, titleHint: string, coverHint: string): Promise<void> {
    this.subjectId = subjectId;
    if (titleHint.length > 0 && this.subject.nameCn.length === 0) {
      this.subject.nameCn = titleHint;
    }
    if (coverHint.length > 0 && this.subject.coverUrl.length === 0) {
      this.subject.coverUrl = coverHint;
    }
    this.isLoading = true;
    this.errorMessage = '';

    const session: AppSessionStore = AppSessionStore.getInstance();
    const token: string = session.isLoggedIn ? session.accessToken : '';

    const detailPromise: Promise<RepoResponse<SubjectItem | null>> = BangumiRepository.fetchSubjectDetail(subjectId, token);
    const charPromise: Promise<RepoResponse<CharacterItem[]>> = BangumiRepository.fetchSubjectCharacters(subjectId);
    const staffPromise: Promise<RepoResponse<StaffItem[]>> = BangumiRepository.fetchSubjectPersons(subjectId);
    const relPromise: Promise<RepoResponse<RelatedSubjectItem[]>> = BangumiRepository.fetchSubjectRelations(subjectId);
    const cmtPromise: Promise<RepoResponse<SubjectCommentItem[]>> = BangumiRepository.fetchSubjectComments(subjectId);
    const epPromise: Promise<RepoResponse<EpisodeItem[]>> = session.isLoggedIn
      ? BangumiRepository.fetchUserSubjectEpisodes(subjectId, token, 50)
      : BangumiRepository.fetchSubjectEpisodes(subjectId, 50, 0);

    const detailRes: RepoResponse<SubjectItem | null> = await detailPromise;
    if (detailRes.ok && detailRes.data !== null) {
      this.subject = detailRes.data;
    } else {
      this.errorMessage = detailRes.errorMessage;
    }

    const epRes: RepoResponse<EpisodeItem[]> = await epPromise;
    if (epRes.ok) {
      this.episodes = epRes.data;
    } else if (session.isLoggedIn) {
      const pubEpRes: RepoResponse<EpisodeItem[]> = await BangumiRepository.fetchSubjectEpisodes(subjectId, 50, 0);
      if (pubEpRes.ok) {
        this.episodes = pubEpRes.data;
      }
    }

    const charRes: RepoResponse<CharacterItem[]> = await charPromise;
    if (charRes.ok) {
      this.characters = charRes.data;
    }

    const staffRes: RepoResponse<StaffItem[]> = await staffPromise;
    if (staffRes.ok) {
      this.staffList = staffRes.data;
    }

    const relRes: RepoResponse<RelatedSubjectItem[]> = await relPromise;
    if (relRes.ok) {
      this.relations = relRes.data;
    }

    const cmtRes: RepoResponse<SubjectCommentItem[]> = await cmtPromise;
    if (cmtRes.ok) {
      this.comments = cmtRes.data;
    }

    if (session.isLoggedIn && session.currentUser.username.length > 0) {
      const colRes: RepoResponse<UserCollectionItem | null> = await BangumiRepository.fetchUserSubjectCollection(
        session.currentUser.username,
        subjectId,
        token
      );
      if (colRes.ok && colRes.data !== null) {
        this.userCollectionType = colRes.data.collectionType;
        this.userRate = colRes.data.rate;
        this.userComment = colRes.data.comment;
      }
    } else {
      this.applyLocalTrackedState();
    }

    this.isLoading = false;
  }

  private applyLocalTrackedState(): void {
    const locals: LocalTrackedRecord[] = BangumiRepository.loadLocalTracked();
    for (let i: number = 0; i < locals.length; i++) {
      if (locals[i].subjectId === this.subjectId) {
        this.isLocallyTracked = true;
        const watchedSet: Set<number> = new Set<number>(locals[i].watchedEpIds);
        const wishSet: Set<number> = new Set<number>(locals[i].wishEpIds);
        const dropSet: Set<number> = new Set<number>(locals[i].droppedEpIds);
        const updated: EpisodeItem[] = [];
        for (let j: number = 0; j < this.episodes.length; j++) {
          const ep: EpisodeItem = this.episodes[j];
          if (watchedSet.has(ep.id)) {
            ep.userStatus = EpisodeStatusCode.WATCHED;
          } else if (wishSet.has(ep.id)) {
            ep.userStatus = EpisodeStatusCode.WISH;
          } else if (dropSet.has(ep.id)) {
            ep.userStatus = EpisodeStatusCode.DROPPED;
          } else {
            ep.userStatus = EpisodeStatusCode.NOT_COLLECTED;
          }
          updated.push(ep);
        }
        this.episodes = updated;
        return;
      }
    }
    this.isLocallyTracked = false;
  }

  private async persistLocalEpisodes(): Promise<void> {
    const watchedIds: number[] = [];
    const wishIds: number[] = [];
    const droppedIds: number[] = [];
    for (let i: number = 0; i < this.episodes.length; i++) {
      const st: number = this.episodes[i].userStatus;
      if (st === EpisodeStatusCode.WATCHED) {
        watchedIds.push(this.episodes[i].id);
      } else if (st === EpisodeStatusCode.WISH) {
        wishIds.push(this.episodes[i].id);
      } else if (st === EpisodeStatusCode.DROPPED) {
        droppedIds.push(this.episodes[i].id);
      }
    }
    await BangumiRepository.addOrUpdateLocalTracked(this.subject, watchedIds, wishIds, droppedIds);
    this.isLocallyTracked = true;
  }

  toggleSummary(): void {
    this.summaryExpanded = !this.summaryExpanded;
  }

  toggleStaffExpanded(): void {
    this.staffExpanded = !this.staffExpanded;
  }

  async toggleLocalTrack(): Promise<string> {
    if (this.isLocallyTracked) {
      await BangumiRepository.removeLocalTracked(this.subjectId);
      this.isLocallyTracked = false;
      AppSessionStore.getInstance().notifyProgressChanged();
      return '已从本地追番移除';
    }
    await this.persistLocalEpisodes();
    AppSessionStore.getInstance().notifyProgressChanged();
    return '已加入本地追番进度';
  }

  async saveCloudCollection(collectionType: number, rate: number, comment: string): Promise<string> {
    const session: AppSessionStore = AppSessionStore.getInstance();
    if (!session.isLoggedIn) {
      return '请先绑定 Bangumi Token';
    }
    this.isSavingCollection = true;
    const res: RepoResponse<boolean> = await BangumiRepository.updateUserSubjectCollection(
      this.subjectId,
      collectionType,
      rate,
      comment,
      session.accessToken
    );
    this.isSavingCollection = false;
    if (res.ok) {
      this.userCollectionType = collectionType;
      this.userRate = rate;
      this.userComment = comment;
      session.notifyProgressChanged();
      return '收藏与评价已同步至 Bangumi';
    }
    return res.errorMessage.length > 0 ? res.errorMessage : '同步收藏失败';
  }

  async toggleEpisodeWatched(ep: EpisodeItem): Promise<string> {
    const nextStatus: number = ep.userStatus === EpisodeStatusCode.WATCHED
      ? EpisodeStatusCode.NOT_COLLECTED
      : EpisodeStatusCode.WATCHED;
    return this.setEpisodeStatus(ep, nextStatus);
  }

  async setEpisodeStatus(ep: EpisodeItem, nextStatus: number): Promise<string> {
    const prevStatus: number = ep.userStatus;
    const updated: EpisodeItem[] = [];
    for (let i: number = 0; i < this.episodes.length; i++) {
      const item: EpisodeItem = this.episodes[i];
      if (item.id === ep.id) {
        item.userStatus = nextStatus;
      }
      updated.push(item);
    }
    this.episodes = updated;

    const session: AppSessionStore = AppSessionStore.getInstance();
    if (session.isLoggedIn) {
      if (this.userCollectionType === CollectionTypeCode.NONE) {
        await BangumiRepository.updateUserSubjectCollection(
          this.subjectId,
          CollectionTypeCode.DOING,
          this.userRate,
          this.userComment,
          session.accessToken
        );
        this.userCollectionType = CollectionTypeCode.DOING;
      }
      const res: RepoResponse<boolean> = await BangumiRepository.updateUserEpisodeStatus(
        ep.id,
        nextStatus,
        session.accessToken
      );
      if (!res.ok) {
        ep.userStatus = prevStatus;
        this.episodes = this.episodes.slice();
        return res.errorMessage.length > 0 ? res.errorMessage : '章节同步失败';
      }
      session.notifyProgressChanged();
      return `已同步：第 ${ep.displayNumber()} 话 → ${EpisodeStatusCode.label(nextStatus)}`;
    } else {
      await this.persistLocalEpisodes();
      session.notifyProgressChanged();
      return `第 ${ep.displayNumber()} 话已设为「${EpisodeStatusCode.label(nextStatus)}」（本地）`;
    }
  }

  async watchUpToEpisode(targetEp: EpisodeItem): Promise<string> {
    const prevSnapshot: number[] = [];
    const targetIds: number[] = [];
    const updated: EpisodeItem[] = [];

    for (let i: number = 0; i < this.episodes.length; i++) {
      const item: EpisodeItem = this.episodes[i];
      prevSnapshot.push(item.userStatus);
      if (item.sort <= targetEp.sort && item.userStatus !== EpisodeStatusCode.WATCHED) {
        item.userStatus = EpisodeStatusCode.WATCHED;
        targetIds.push(item.id);
      }
      updated.push(item);
    }

    if (targetIds.length === 0) {
      return `第 ${targetEp.displayNumber()} 话及之前均已看过`;
    }
    this.episodes = updated;

    const session: AppSessionStore = AppSessionStore.getInstance();
    if (session.isLoggedIn) {
      if (this.userCollectionType === CollectionTypeCode.NONE) {
        await BangumiRepository.updateUserSubjectCollection(
          this.subjectId,
          CollectionTypeCode.DOING,
          this.userRate,
          this.userComment,
          session.accessToken
        );
        this.userCollectionType = CollectionTypeCode.DOING;
      }
      const res: RepoResponse<boolean> = await BangumiRepository.batchUpdateUserEpisodes(
        this.subjectId,
        targetIds,
        EpisodeStatusCode.WATCHED,
        session.accessToken
      );
      if (!res.ok) {
        const rollback: EpisodeItem[] = [];
        for (let i: number = 0; i < this.episodes.length; i++) {
          this.episodes[i].userStatus = prevSnapshot[i];
          rollback.push(this.episodes[i]);
        }
        this.episodes = rollback;
        return res.errorMessage.length > 0 ? res.errorMessage : '批量同步失败';
      }
      session.notifyProgressChanged();
      return `已批量看到第 ${targetEp.displayNumber()} 话（共更新 ${targetIds.length} 话）`;
    } else {
      await this.persistLocalEpisodes();
      session.notifyProgressChanged();
      return `已看到第 ${targetEp.displayNumber()} 话（本地更新 ${targetIds.length} 话）`;
    }
  }
}
