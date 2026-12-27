import {
  CharacterDetailData,
  CharacterSubjectWork,
  CharacterVoiceActor
} from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';

@ObservedV2
export class CharacterDetailViewModel {
  @Trace isLoading: boolean = true;
  @Trace errorMessage: string = '';
  @Trace detail: CharacterDetailData = new CharacterDetailData();
  @Trace subjects: CharacterSubjectWork[] = [];
  @Trace voiceActors: CharacterVoiceActor[] = [];
  @Trace summaryExpanded: boolean = false;

  toggleSummary(): void {
    this.summaryExpanded = !this.summaryExpanded;
  }

  async load(characterId: number, nameHint: string, avatarHint: string): Promise<void> {
    this.isLoading = true;
    this.errorMessage = '';
    if (nameHint.length > 0 && this.detail.name.length === 0) {
      this.detail.name = nameHint;
    }
    if (avatarHint.length > 0 && this.detail.avatarUrl.length === 0) {
      this.detail.avatarUrl = avatarHint;
    }
    const detailP: Promise<RepoResponse<CharacterDetailData | null>> = BangumiRepository.fetchCharacterDetail(characterId);
    const subjP: Promise<RepoResponse<CharacterSubjectWork[]>> = BangumiRepository.fetchCharacterSubjects(characterId);
    const vaP: Promise<RepoResponse<CharacterVoiceActor[]>> = BangumiRepository.fetchCharacterPersons(characterId);

    const detailRes: RepoResponse<CharacterDetailData | null> = await detailP;
    if (detailRes.ok && detailRes.data !== null) {
      this.detail = detailRes.data;
    } else {
      this.errorMessage = detailRes.errorMessage;
    }

    const subjRes: RepoResponse<CharacterSubjectWork[]> = await subjP;
    if (subjRes.ok) {
      this.subjects = subjRes.data;
    }

    const vaRes: RepoResponse<CharacterVoiceActor[]> = await vaP;
    if (vaRes.ok) {
      this.voiceActors = vaRes.data;
    }

    this.isLoading = false;
  }
}