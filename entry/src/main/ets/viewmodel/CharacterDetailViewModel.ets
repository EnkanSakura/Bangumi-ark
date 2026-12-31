import {
  CharacterDetailData,
  CharacterSubjectWork,
  CharacterVoiceActor,
  InfoboxRow
} from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';

@ObservedV2
export class CharacterDetailViewModel {
  @Trace isLoadingDetail: boolean = false;
  @Trace isLoadingSubjects: boolean = false;
  @Trace isLoadingVoiceActors: boolean = false;
  @Trace errorMessage: string = '';
  @Trace detail: CharacterDetailData = new CharacterDetailData();
  @Trace subjects: CharacterSubjectWork[] = [];
  @Trace voiceActors: CharacterVoiceActor[] = [];
  @Trace summaryExpanded: boolean = false;

  toggleSummary(): void {
    this.summaryExpanded = !this.summaryExpanded;
  }

  private static hydrateDetail(raw: CharacterDetailData): CharacterDetailData {
    const d: CharacterDetailData = new CharacterDetailData();
    d.id = raw.id ?? 0;
    d.name = raw.name ?? '';
    d.summary = raw.summary ?? '';
    d.avatarUrl = raw.avatarUrl ?? '';
    d.avatarLargeUrl = raw.avatarLargeUrl ?? '';
    d.gender = raw.gender ?? '';
    d.birthdayText = raw.birthdayText ?? '';
    d.collectsCount = raw.collectsCount ?? 0;
    d.commentsCount = raw.commentsCount ?? 0;
    if (Array.isArray(raw.infobox)) {
      const rows: InfoboxRow[] = [];
      for (let i: number = 0; i < raw.infobox.length; i++) {
        rows.push(new InfoboxRow(raw.infobox[i].key ?? '', raw.infobox[i].value ?? ''));
      }
      d.infobox = rows;
    }
    return d;
  }

  private static hydrateWorks(rawList: CharacterSubjectWork[]): CharacterSubjectWork[] {
    const out: CharacterSubjectWork[] = [];
    for (let i: number = 0; i < rawList.length; i++) {
      const r: CharacterSubjectWork = rawList[i];
      const w: CharacterSubjectWork = new CharacterSubjectWork();
      w.subjectId = r.subjectId ?? 0;
      w.subjectType = r.subjectType ?? 2;
      w.name = r.name ?? '';
      w.nameCn = r.nameCn ?? '';
      w.staffRole = r.staffRole ?? '';
      w.coverUrl = r.coverUrl ?? '';
      if (w.subjectId > 0) {
        out.push(w);
      }
    }
    return out;
  }

  async load(characterId: number, nameHint: string, avatarHint: string): Promise<void> {
    this.errorMessage = '';

    const cachedDetail: CharacterDetailData | null = await BangumiRepository.loadCachedJsonAsync<CharacterDetailData>(`char_detail_${characterId}`);
    if (cachedDetail !== null && (cachedDetail.id ?? 0) > 0) {
      this.detail = CharacterDetailViewModel.hydrateDetail(cachedDetail);
    } else {
      const d: CharacterDetailData = new CharacterDetailData();
      d.id = characterId;
      d.name = nameHint;
      d.avatarUrl = avatarHint;
      this.detail = d;
    }

    const cachedSubj: CharacterSubjectWork[] | null = await BangumiRepository.loadCachedJsonAsync<CharacterSubjectWork[]>(`char_subjects_${characterId}`);
    if (cachedSubj !== null && Array.isArray(cachedSubj) && cachedSubj.length > 0) {
      this.subjects = CharacterDetailViewModel.hydrateWorks(cachedSubj);
    }

    const cachedVas: CharacterVoiceActor[] | null = await BangumiRepository.loadCachedJsonAsync<CharacterVoiceActor[]>(`char_vas_${characterId}`);
    if (cachedVas !== null && Array.isArray(cachedVas) && cachedVas.length > 0) {
      this.voiceActors = cachedVas;
    }

    this.isLoadingDetail = this.detail.summary.length === 0 && this.detail.infobox.length === 0;
    this.isLoadingSubjects = this.subjects.length === 0;
    this.isLoadingVoiceActors = this.voiceActors.length === 0;

    const detailP: Promise<void> = BangumiRepository.fetchCharacterDetail(characterId)
      .then((res: RepoResponse<CharacterDetailData | null>) => {
        if (res.ok && res.data !== null) {
          this.detail = res.data;
          BangumiRepository.saveCachedJson<CharacterDetailData>(`char_detail_${characterId}`, res.data);
          this.errorMessage = '';
        } else if (this.detail.summary.length === 0 && this.detail.infobox.length === 0) {
          this.errorMessage = res.errorMessage;
        }
      })
      .finally(() => {
        this.isLoadingDetail = false;
      });

    const subjP: Promise<void> = BangumiRepository.fetchCharacterSubjects(characterId)
      .then((res: RepoResponse<CharacterSubjectWork[]>) => {
        if (res.ok) {
          this.subjects = res.data;
          if (res.data.length > 0) {
            BangumiRepository.saveCachedJson<CharacterSubjectWork[]>(`char_subjects_${characterId}`, res.data);
          }
        }
      })
      .finally(() => {
        this.isLoadingSubjects = false;
      });

    const vaP: Promise<void> = BangumiRepository.fetchCharacterPersons(characterId)
      .then((res: RepoResponse<CharacterVoiceActor[]>) => {
        if (res.ok) {
          this.voiceActors = res.data;
          if (res.data.length > 0) {
            BangumiRepository.saveCachedJson<CharacterVoiceActor[]>(`char_vas_${characterId}`, res.data);
          }
        }
      })
      .finally(() => {
        this.isLoadingVoiceActors = false;
      });

    await Promise.all([detailP, subjP, vaP]);
  }
}
