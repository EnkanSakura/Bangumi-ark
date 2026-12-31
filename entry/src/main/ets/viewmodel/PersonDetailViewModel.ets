import {
  InfoboxRow,
  PersonDetailData,
  PersonSubjectWork,
  PersonVoicedCharacter
} from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';

@ObservedV2
export class PersonDetailViewModel {
  @Trace isLoadingDetail: boolean = false;
  @Trace isLoadingSubjects: boolean = false;
  @Trace isLoadingCharacters: boolean = false;
  @Trace errorMessage: string = '';
  @Trace detail: PersonDetailData = new PersonDetailData();
  @Trace subjects: PersonSubjectWork[] = [];
  @Trace characters: PersonVoicedCharacter[] = [];
  @Trace summaryExpanded: boolean = false;

  toggleSummary(): void {
    this.summaryExpanded = !this.summaryExpanded;
  }

  private static hydrateDetail(raw: PersonDetailData): PersonDetailData {
    const d: PersonDetailData = new PersonDetailData();
    d.id = raw.id ?? 0;
    d.name = raw.name ?? '';
    d.summary = raw.summary ?? '';
    d.avatarUrl = raw.avatarUrl ?? '';
    d.avatarLargeUrl = raw.avatarLargeUrl ?? '';
    d.careers = Array.isArray(raw.careers) ? raw.careers : [];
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

  private static hydrateWorks(rawList: PersonSubjectWork[]): PersonSubjectWork[] {
    const out: PersonSubjectWork[] = [];
    for (let i: number = 0; i < rawList.length; i++) {
      const r: PersonSubjectWork = rawList[i];
      const w: PersonSubjectWork = new PersonSubjectWork();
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

  async load(personId: number, nameHint: string, avatarHint: string): Promise<void> {
    this.errorMessage = '';

    const cachedDetail: PersonDetailData | null = await BangumiRepository.loadCachedJsonAsync<PersonDetailData>(`person_detail_${personId}`);
    if (cachedDetail !== null && (cachedDetail.id ?? 0) > 0) {
      this.detail = PersonDetailViewModel.hydrateDetail(cachedDetail);
    } else {
      const d: PersonDetailData = new PersonDetailData();
      d.id = personId;
      d.name = nameHint;
      d.avatarUrl = avatarHint;
      this.detail = d;
    }

    const cachedSubj: PersonSubjectWork[] | null = await BangumiRepository.loadCachedJsonAsync<PersonSubjectWork[]>(`person_subjects_${personId}`);
    if (cachedSubj !== null && Array.isArray(cachedSubj) && cachedSubj.length > 0) {
      this.subjects = PersonDetailViewModel.hydrateWorks(cachedSubj);
    }

    const cachedChars: PersonVoicedCharacter[] | null = await BangumiRepository.loadCachedJsonAsync<PersonVoicedCharacter[]>(`person_chars_${personId}`);
    if (cachedChars !== null && Array.isArray(cachedChars) && cachedChars.length > 0) {
      this.characters = cachedChars;
    }

    this.isLoadingDetail = this.detail.summary.length === 0 && this.detail.infobox.length === 0;
    this.isLoadingSubjects = this.subjects.length === 0;
    this.isLoadingCharacters = this.characters.length === 0;

    const detailP: Promise<void> = BangumiRepository.fetchPersonDetail(personId)
      .then((res: RepoResponse<PersonDetailData | null>) => {
        if (res.ok && res.data !== null) {
          this.detail = res.data;
          BangumiRepository.saveCachedJson<PersonDetailData>(`person_detail_${personId}`, res.data);
          this.errorMessage = '';
        } else if (this.detail.summary.length === 0 && this.detail.infobox.length === 0) {
          this.errorMessage = res.errorMessage;
        }
      })
      .finally(() => {
        this.isLoadingDetail = false;
      });

    const subjP: Promise<void> = BangumiRepository.fetchPersonSubjects(personId)
      .then((res: RepoResponse<PersonSubjectWork[]>) => {
        if (res.ok) {
          this.subjects = res.data;
          if (res.data.length > 0) {
            BangumiRepository.saveCachedJson<PersonSubjectWork[]>(`person_subjects_${personId}`, res.data);
          }
        }
      })
      .finally(() => {
        this.isLoadingSubjects = false;
      });

    const charP: Promise<void> = BangumiRepository.fetchPersonCharacters(personId)
      .then((res: RepoResponse<PersonVoicedCharacter[]>) => {
        if (res.ok) {
          this.characters = res.data;
          if (res.data.length > 0) {
            BangumiRepository.saveCachedJson<PersonVoicedCharacter[]>(`person_chars_${personId}`, res.data);
          }
        }
      })
      .finally(() => {
        this.isLoadingCharacters = false;
      });

    await Promise.all([detailP, subjP, charP]);
  }
}
