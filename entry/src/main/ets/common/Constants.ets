import BuildProfile from 'BuildProfile';

export class ApiConstants {
  static readonly API_BASE: string = 'https://api.bgm.tv';
  static readonly WEB_BASE: string = 'https://bgm.tv';
  static readonly TOKEN_PORTAL_URL: string = 'https://next.bgm.tv/demo/access-token';
  static readonly APP_VERSION: string = BuildProfile.VERSION_NAME;
  static readonly APP_VERSION_CODE: number = BuildProfile.VERSION_CODE;
  static readonly USER_AGENT_DEVELOPER: string = 'enkansakura';
  static readonly USER_AGENT_APP: string = 'Bangumi-ark';
  static readonly USER_AGENT_HOMEPAGE: string = 'https://github.com/EnkanSakura/Bangumi-ark';
  static readonly USER_AGENT: string = ApiConstants.buildUserAgent(ApiConstants.APP_VERSION);
  static readonly BUNDLE_NAME: string = 'top.myon.BangumiArk';
  static readonly LICENSE_ID: string = 'MITNA-1.1.471';
  static readonly LICENSE_SPDX: string = 'LicenseRef-MITNA-1.1.471';
  static readonly REPO_RELEASES_URL: string = 'https://github.com/EnkanSakura/Bangumi-ark/releases';
  static readonly REPO_ISSUES_URL: string = 'https://github.com/EnkanSakura/Bangumi-ark/issues';
  static readonly REPO_LICENSE_URL: string = 'https://github.com/EnkanSakura/Bangumi-ark/blob/main/LICENSE';
  static readonly REF_CZY0729_URL: string = 'https://github.com/czy0729/Bangumi';
  static readonly REF_BANGUMI_API_URL: string = 'https://github.com/bangumi/api';
  static readonly REF_ANITABI_URL: string = 'https://www.anitabi.cn/';
  static readonly QUIETSTART_APP_ID: number = 920;
  static readonly QUIETSTART_CHANNEL: string = 'stable';
  static readonly QUIETSTART_API_BASE: string = 'https://quietstart.store';
  static readonly QUIETSTART_STORE_URL: string = 'https://quietstart.store/app/920';
  static readonly QUIETSTART_BUNDLE_NAME: string = 'com.tonghongxiang.hapstore';
  static readonly QUIETSTART_ABILITY_NAME: string = 'EntryAbility';

  static buildUserAgent(version: string = ApiConstants.APP_VERSION): string {
    const normalized: string = version.trim().length > 0 ? version.trim() : ApiConstants.APP_VERSION;
    return `${ApiConstants.USER_AGENT_DEVELOPER}/${ApiConstants.USER_AGENT_APP}/${normalized} (HarmonyOS) (${ApiConstants.USER_AGENT_HOMEPAGE})`;
  }
  static readonly DEFAULT_PROXY_HOST: string = '127.0.0.1';
  static readonly DEFAULT_PROXY_PORT: number = 7890;
  static readonly CONNECT_TIMEOUT_MS: number = 15000;
  static readonly READ_TIMEOUT_MS: number = 20000;
}

export class RouteNames {
  static readonly SUBJECT_DETAIL: string = 'SubjectDetail';
  static readonly SEARCH: string = 'Search';
  static readonly TOPIC_DETAIL: string = 'TopicDetail';
  static readonly SETTINGS: string = 'Settings';
  static readonly EPISODE_DETAIL: string = 'EpisodeDetail';
  static readonly CHARACTER_DETAIL: string = 'CharacterDetail';
  static readonly PERSON_DETAIL: string = 'PersonDetail';
  static readonly CHANNEL: string = 'Channel';
  static readonly RANK_LIST: string = 'RankList';
  static readonly NEW_SEASON: string = 'NewSeason';
  static readonly CATALOG_LIST: string = 'CatalogList';
  static readonly CATALOG_DETAIL: string = 'CatalogDetail';
  static readonly YEARBOOK: string = 'Yearbook';
  static readonly TAG_BROWSER: string = 'TagBrowser';
  static readonly BLOG_LIST: string = 'BlogList';
  static readonly BLOG_DETAIL: string = 'BlogDetail';
  static readonly GROUP_LIST: string = 'GroupList';
  static readonly GROUP_DETAIL: string = 'GroupDetail';
  static readonly WEB_LOGIN: string = 'WebLogin';
}

export class ChannelMeta {
  static readonly ALL_SLUGS: string[] = ['anime', 'book', 'game', 'music', 'real'];

  static slugToTypeCode(slug: string): number {
    if (slug === 'book') {
      return SubjectTypeCode.BOOK;
    }
    if (slug === 'music') {
      return SubjectTypeCode.MUSIC;
    }
    if (slug === 'game') {
      return SubjectTypeCode.GAME;
    }
    if (slug === 'real') {
      return SubjectTypeCode.REAL;
    }
    return SubjectTypeCode.ANIME;
  }

  static typeCodeToSlug(code: number): string {
    if (code === SubjectTypeCode.BOOK) {
      return 'book';
    }
    if (code === SubjectTypeCode.MUSIC) {
      return 'music';
    }
    if (code === SubjectTypeCode.GAME) {
      return 'game';
    }
    if (code === SubjectTypeCode.REAL) {
      return 'real';
    }
    return 'anime';
  }

  static slugToLabel(slug: string): string {
    return SubjectTypeCode.label(ChannelMeta.slugToTypeCode(slug));
  }

  static isValidSlug(slug: string): boolean {
    return slug === 'anime' || slug === 'book' || slug === 'game' || slug === 'music' || slug === 'real';
  }
}

export class SubjectTypeCode {
  static readonly BOOK: number = 1;
  static readonly ANIME: number = 2;
  static readonly MUSIC: number = 3;
  static readonly GAME: number = 4;
  static readonly REAL: number = 6;

  static label(code: number): string {
    if (code === SubjectTypeCode.BOOK) {
      return '书籍';
    }
    if (code === SubjectTypeCode.ANIME) {
      return '动画';
    }
    if (code === SubjectTypeCode.MUSIC) {
      return '音乐';
    }
    if (code === SubjectTypeCode.GAME) {
      return '游戏';
    }
    if (code === SubjectTypeCode.REAL) {
      return '三次元';
    }
    return '条目';
  }

  static actionVerb(code: number, collectionType: number): string {
    const isBook: boolean = code === SubjectTypeCode.BOOK;
    const isMusic: boolean = code === SubjectTypeCode.MUSIC;
    const isGame: boolean = code === SubjectTypeCode.GAME;
    if (collectionType === CollectionTypeCode.WISH) {
      if (isBook) {
        return '想读';
      }
      if (isMusic) {
        return '想听';
      }
      if (isGame) {
        return '想玩';
      }
      return '想看';
    }
    if (collectionType === CollectionTypeCode.COLLECT) {
      if (isBook) {
        return '读过';
      }
      if (isMusic) {
        return '听过';
      }
      if (isGame) {
        return '玩过';
      }
      return '看过';
    }
    if (collectionType === CollectionTypeCode.DOING) {
      if (isBook) {
        return '在读';
      }
      if (isMusic) {
        return '在听';
      }
      if (isGame) {
        return '在玩';
      }
      return '在看';
    }
    if (collectionType === CollectionTypeCode.ON_HOLD) {
      return '搁置';
    }
    if (collectionType === CollectionTypeCode.DROPPED) {
      return '抛弃';
    }
    return '收藏';
  }
}

export class CollectionTypeCode {
  static readonly NONE: number = 0;
  static readonly WISH: number = 1;
  static readonly COLLECT: number = 2;
  static readonly DOING: number = 3;
  static readonly ON_HOLD: number = 4;
  static readonly DROPPED: number = 5;

  static label(code: number): string {
    if (code === CollectionTypeCode.WISH) {
      return '想看';
    }
    if (code === CollectionTypeCode.COLLECT) {
      return '看过';
    }
    if (code === CollectionTypeCode.DOING) {
      return '在看';
    }
    if (code === CollectionTypeCode.ON_HOLD) {
      return '搁置';
    }
    if (code === CollectionTypeCode.DROPPED) {
      return '抛弃';
    }
    return '未收藏';
  }
}

export class EpisodeStatusCode {
  static readonly NOT_COLLECTED: number = 0;
  static readonly WISH: number = 1;
  static readonly WATCHED: number = 2;
  static readonly DROPPED: number = 3;

  static label(code: number): string {
    if (code === EpisodeStatusCode.WISH) {
      return '想看';
    }
    if (code === EpisodeStatusCode.WATCHED) {
      return '看过';
    }
    if (code === EpisodeStatusCode.DROPPED) {
      return '抛弃';
    }
    return '未看';
  }
}

export class FilterOption {
  key: string = '';
  label: string = '';
  code: number = 0;

  constructor(key: string, label: string, code: number = 0) {
    this.key = key;
    this.label = label;
    this.code = code;
  }
}