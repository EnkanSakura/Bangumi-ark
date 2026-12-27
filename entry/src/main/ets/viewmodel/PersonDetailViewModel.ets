import {
  PersonDetailData,
  PersonSubjectWork,
  PersonVoicedCharacter
} from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';

@ObservedV2
export class PersonDetailViewModel {
  @Trace isLoading: boolean = true;
  @Trace errorMessage: string = '';
  @Trace detail: PersonDetailData = new PersonDetailData();
  @Trace subjects: PersonSubjectWork[] = [];
  @Trace characters: PersonVoicedCharacter[] = [];
  @Trace summaryExpanded: boolean = false;

  toggleSummary(): void {
    this.summaryExpanded = !this.summaryExpanded;
  }

  async load(personId: number, nameHint: string, avatarHint: string): Promise<void> {
    this.isLoading = true;
    this.errorMessage = '';
    if (nameHint.length > 0 && this.detail.name.length === 0) {
      this.detail.name = nameHint;
    }
    if (avatarHint.length > 0 && this.detail.avatarUrl.length === 0) {
      this.detail.avatarUrl = avatarHint;
    }
    const detailP: Promise<RepoResponse<PersonDetailData | null>> = BangumiRepository.fetchPersonDetail(personId);
    const subjP: Promise<RepoResponse<PersonSubjectWork[]>> = BangumiRepository.fetchPersonSubjects(personId);
    const charP: Promise<RepoResponse<PersonVoicedCharacter[]>> = BangumiRepository.fetchPersonCharacters(personId);

    const detailRes: RepoResponse<PersonDetailData | null> = await detailP;
    if (detailRes.ok && detailRes.data !== null) {
      this.detail = detailRes.data;
    } else {
      this.errorMessage = detailRes.errorMessage;
    }

    const subjRes: RepoResponse<PersonSubjectWork[]> = await subjP;
    if (subjRes.ok) {
      this.subjects = subjRes.data;
    }

    const charRes: RepoResponse<PersonVoicedCharacter[]> = await charP;
    if (charRes.ok) {
      this.characters = charRes.data;
    }

    this.isLoading = false;
  }
}