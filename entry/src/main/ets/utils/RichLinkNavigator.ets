import { RouteNames } from '../common/Constants';
import {
  BlogDetailRouteParam,
  CatalogDetailRouteParam,
  CharacterDetailRouteParam,
  GroupDetailRouteParam,
  PersonDetailRouteParam,
  SubjectDetailRouteParam,
  TopicDetailRouteParam
} from '../model/BangumiModels';
import { AppSessionStore } from '../viewmodel/AppSessionStore';
import { RichContentParser, RichLinkTarget } from './RichContentParser';

/**
 * Route a clicked rich-content URL either to an in-app NavDestination (for Bangumi internal links)
 * or to the system browser (for external or unsupported Bangumi web paths).
 * Returns true if handled via in-app navigation, false if opened externally or ignored.
 */
export function openRichLink(
  rawUrl: string,
  navPathStack: NavPathStack,
  session: AppSessionStore
): boolean {
  const target: RichLinkTarget = RichContentParser.classifyLink(rawUrl, session.settings.webBaseUrl());
  if (target.kind === 'none' || target.url.length === 0) {
    return false;
  }
  if (target.kind === 'subject' && target.id > 0) {
    session.setBarsHidden(false);
    const param: SubjectDetailRouteParam = {
      subjectId: target.id,
      titleHint: `条目 #${target.id}`,
      coverHint: ''
    };
    navPathStack.pushPathByName(RouteNames.SUBJECT_DETAIL, param);
    return true;
  }
  if (target.kind === 'blog' && target.id > 0) {
    session.setBarsHidden(false);
    const param: BlogDetailRouteParam = {
      blogId: `${target.id}`,
      titleHint: `日志 #${target.id}`,
      authorHint: '',
      subjectIdHint: 0,
      subjectTitleHint: '',
      webUrl: target.url
    };
    navPathStack.pushPathByName(RouteNames.BLOG_DETAIL, param);
    return true;
  }
  if (target.kind === 'topic' && target.id > 0) {
    session.setBarsHidden(false);
    const param: TopicDetailRouteParam = {
      topicId: `${target.id}`,
      topicType: target.topicType.length > 0 ? target.topicType : 'group',
      titleHint: `话题 #${target.id}`,
      sourceHint: '',
      webUrl: target.url
    };
    navPathStack.pushPathByName(RouteNames.TOPIC_DETAIL, param);
    return true;
  }
  if (target.kind === 'character' && target.id > 0) {
    session.setBarsHidden(false);
    const param: CharacterDetailRouteParam = {
      characterId: target.id,
      nameHint: `角色 #${target.id}`,
      avatarHint: ''
    };
    navPathStack.pushPathByName(RouteNames.CHARACTER_DETAIL, param);
    return true;
  }
  if (target.kind === 'person' && target.id > 0) {
    session.setBarsHidden(false);
    const param: PersonDetailRouteParam = {
      personId: target.id,
      nameHint: `人物 #${target.id}`,
      avatarHint: ''
    };
    navPathStack.pushPathByName(RouteNames.PERSON_DETAIL, param);
    return true;
  }
  if (target.kind === 'catalog' && target.id > 0) {
    session.setBarsHidden(false);
    const param: CatalogDetailRouteParam = {
      catalogId: `${target.id}`,
      titleHint: `目录 #${target.id}`,
      authorHint: '',
      webUrl: target.url
    };
    navPathStack.pushPathByName(RouteNames.CATALOG_DETAIL, param);
    return true;
  }
  if (target.kind === 'group' && target.slug.length > 0) {
    session.setBarsHidden(false);
    const param: GroupDetailRouteParam = {
      groupSlug: target.slug,
      nameHint: target.slug,
      iconHint: '',
      memberHint: '',
      webUrl: target.url
    };
    navPathStack.pushPathByName(RouteNames.GROUP_DETAIL, param);
    return true;
  }
  session.openExternalUrl(target.url);
  return false;
}
