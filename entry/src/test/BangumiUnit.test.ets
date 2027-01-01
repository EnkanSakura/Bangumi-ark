import { describe, it, expect } from '@ohos/hypium';
import BuildProfile from 'BuildProfile';
import { ApiConstants, CollectionTypeCode, SubjectTypeCode } from '../main/ets/common/Constants';
import { DesignTokens } from '../main/ets/common/DesignTokens';
import { ThemePalette } from '../main/ets/common/ThemePalette';
import { AppSettings, WebDavConfig } from '../main/ets/model/AppSettings';
import {
  AnitabiPointItem,
  BlogDetailData,
  CAPSULE_CATEGORY_OPTIONS,
  CatalogDetailData,
  CatalogItem,
  ChannelBlogItem,
  ChannelPageData,
  EpisodeItem,
  GroupDetailData,
  GroupItem,
  PaginationInfo,
  RakuenTopicItem,
  RatingBucket,
  SubjectCommentItem,
  SubjectItem,
  SubjectTopicItem,
  TimelineActorHint,
  TimelineEventItem,
  TimelinePageData,
  TimelineTargetItem,
  TopicDetailData,
  TopicReplyItem,
  YearbookSection,
  normalizeCapsuleCategory
} from '../main/ets/model/BangumiModels';
import { HtmlParser } from '../main/ets/utils/HtmlParser';
import { HttpClient } from '../main/ets/utils/HttpClient';
import { ImmersiveHelper, ScrollHideDetector } from '../main/ets/utils/ImmersiveHelper';
import { CacheMetaRecord, OriginalImageMetaRecord } from '../main/ets/utils/LocalDatabase';
import {
  ORIG_CACHE_MAX_AGE_MS,
  OriginalImageCache,
  selectOriginalEvictionCandidates
} from '../main/ets/utils/OriginalImageCache';
import { ProxyImageLoader } from '../main/ets/utils/ProxyImageLoader';
import {
  QuietStartUpdateOffer,
  buildQuietStartCheckUrl,
  buildQuietStartDialogMessage,
  buildQuietStartInstallerWant,
  buildQuietStartReleasePageUrl,
  parseQuietStartUpdateResponse
} from '../main/ets/utils/QuietStartUpdateService';
import {
  RichContentDoc,
  RichContentParser,
  RichLinkTarget
} from '../main/ets/utils/RichContentParser';
import {
  RESP_CACHE_MAX_MEMORY_ENTRIES,
  ResponseCacheStore
} from '../main/ets/utils/ResponseCacheStore';
import { TimeFormatHelper } from '../main/ets/utils/TimeFormatHelper';
import { CardRectSnapshot, LongTakeTransform, LongTakeTransitionManager } from '../main/ets/utils/LongTakeTransition';
import { BackupCodec, BackupPayload } from '../main/ets/utils/WebDavSyncService';
import { AppSessionStore } from '../main/ets/viewmodel/AppSessionStore';
import {
  ImageViewerItem,
  clampViewerIndex,
  clampViewerOffset,
  computeDoubleTapTransform,
  formatViewerBytesLabel,
  formatViewerCounter,
  hasDistinctOriginalUrl
} from '../main/ets/views/components/ImageViewer';
import { SubjectDetailViewModel } from '../main/ets/viewmodel/SubjectDetailViewModel';

export default function bangumiUnitTest() {
  describe('BangumiSettingsAndBackupSuite', () => {
    it('defaultProxyShouldBeLocalhost7890', 0, () => {
      const settings: AppSettings = new AppSettings();
      expect(settings.proxyEnabled).assertFalse();
      expect(settings.proxyHost).assertEqual('127.0.0.1');
      expect(settings.proxyPort).assertEqual(7890);
      expect(settings.siteDomain).assertEqual('bgm.tv');
      expect(settings.webBaseUrl()).assertEqual('https://bgm.tv');
    });

    it('globalUserAgentMatchesBangumiSpecAndVersion', 0, () => {
      const expectedVersion: string = BuildProfile.VERSION_NAME;
      const expectedDefault: string =
        `enkansakura/Bangumi-ark/${expectedVersion} (HarmonyOS) (https://github.com/EnkanSakura/Bangumi-ark)`;
      expect(ApiConstants.APP_VERSION).assertEqual(expectedVersion);
      expect(ApiConstants.APP_VERSION_CODE).assertEqual(BuildProfile.VERSION_CODE);
      expect(ApiConstants.USER_AGENT).assertEqual(expectedDefault);
      expect(ApiConstants.buildUserAgent('0.2.0')).assertEqual(
        'enkansakura/Bangumi-ark/0.2.0 (HarmonyOS) (https://github.com/EnkanSakura/Bangumi-ark)'
      );
      expect(ApiConstants.buildUserAgent('   ')).assertEqual(expectedDefault);
      expect(HttpClient.getAppVersion()).assertEqual(expectedVersion);
      expect(HttpClient.getUserAgent()).assertEqual(expectedDefault);

      const headers: Record<string, string> = HttpClient.applyUserAgent({
        'Accept': 'application/json'
      });
      expect(headers['User-Agent']).assertEqual(expectedDefault);
      expect(headers['Accept']).assertEqual('application/json');

      HttpClient.setUserAgentVersion('0.1.1');
      expect(HttpClient.getAppVersion()).assertEqual('0.1.1');
      expect(HttpClient.getUserAgent()).assertEqual(
        'enkansakura/Bangumi-ark/0.1.1 (HarmonyOS) (https://github.com/EnkanSakura/Bangumi-ark)'
      );
      const updatedHeaders: Record<string, string> = HttpClient.applyUserAgent({});
      expect(updatedHeaders['User-Agent']).assertEqual(HttpClient.getUserAgent());

      HttpClient.setUserAgentVersion(ApiConstants.APP_VERSION);
      expect(HttpClient.getUserAgent()).assertEqual(expectedDefault);
    });

    it('settingsJsonRoundtripPreservesPreferences', 0, () => {
      const src: AppSettings = new AppSettings();
      src.proxyEnabled = true;
      src.proxyHost = '127.0.0.1';
      src.proxyPort = 10809;
      src.filterNsfw = false;
      src.siteDomain = 'bangumi.tv';
      src.colorMode = 'dark';
      src.themeColorKey = 'mint';
      src.materialStyle = 'ultra_thin';
      src.autoHideBarsOnScroll = false;
      src.titleLanguage = 'bilingual';
      src.densityMode = 'compact';
      src.enableGridHaptic = false;
      src.defaultTabIndex = 2;
      src.episodeTapAction = 'sheet';
      src.showUnairedEpisodes = false;
      src.defaultRankSubjectType = SubjectTypeCode.GAME;
      src.defaultRakuenFilter = 'group';
      src.rakuenBlockedKeywords = ['剧透', '广告'];
      src.defaultCapsuleType = 'say';
      src.imageQuality = 'medium';
      src.saveSearchHistory = false;

      const restored: AppSettings = AppSettings.fromJson(src.toJson());
      expect(restored.proxyEnabled).assertTrue();
      expect(restored.proxyPort).assertEqual(10809);
      expect(restored.filterNsfw).assertFalse();
      expect(restored.siteDomain).assertEqual('bangumi.tv');
      expect(restored.colorMode).assertEqual('dark');
      expect(restored.themeColorKey).assertEqual('mint');
      expect(restored.materialStyle).assertEqual('ultra_thin');
      expect(restored.autoHideBarsOnScroll).assertFalse();
      expect(restored.titleLanguage).assertEqual('bilingual');
      expect(restored.densityMode).assertEqual('compact');
      expect(restored.defaultTabIndex).assertEqual(2);
      expect(restored.episodeTapAction).assertEqual('sheet');
      expect(restored.showUnairedEpisodes).assertFalse();
      expect(restored.defaultRankSubjectType).assertEqual(SubjectTypeCode.GAME);
      expect(restored.rakuenBlockedKeywords.length).assertEqual(2);
      expect(restored.isTopicBlocked('最新剧透讨论', '小组')).assertTrue();
      expect(restored.isTopicBlocked('常规动画讨论', '茶话会')).assertFalse();
      expect(restored.imageQuality).assertEqual('medium');
      expect(restored.saveSearchHistory).assertFalse();
    });

    it('webDavConfigTargetUrlNormalizesTrailingSlash', 0, () => {
      const cfg: WebDavConfig = new WebDavConfig();
      cfg.serverUrl = 'https://dav.example.com/bangumi///';
      cfg.fileName = 'sync.json';
      expect(cfg.isConfigured()).assertTrue();
      expect(cfg.targetFileUrl()).assertEqual('https://dav.example.com/bangumi/sync.json');
    });

    it('backupCodecRoundtripAndInvalidInput', 0, () => {
      const settings: AppSettings = new AppSettings();
      settings.titleLanguage = 'original';
      const json: string = BackupCodec.buildBackupJson(settings, '[{"subjectId":12}]', '["CLANNAD"]');
      const parsed: BackupPayload | null = BackupCodec.parseBackupJson(json);
      expect(parsed !== null).assertTrue();
      if (parsed !== null) {
        expect(parsed.version).assertEqual(1);
        expect(parsed.settings?.titleLanguage).assertEqual('original');
        expect(parsed.localTracked).assertEqual('[{"subjectId":12}]');
      }
      expect(BackupCodec.parseBackupJson('not json') === null).assertTrue();
      expect(BackupCodec.parseBackupJson('{}') === null).assertTrue();
    });

    it('themePaletteResolvesPresetsAndFallsBackSafely', 0, () => {
      expect(ThemePalette.PRESETS.length >= 6).assertTrue();
      expect(ThemePalette.isValidKey('sakura')).assertTrue();
      expect(ThemePalette.isValidKey('mint')).assertTrue();
      expect(ThemePalette.isValidKey('custom')).assertTrue();
      expect(ThemePalette.isValidKey('unknown_color')).assertFalse();
      expect(ThemePalette.resolvePreset('unknown_color').key).assertEqual('sakura');
      expect(ThemePalette.primaryHex('harmony', false)).assertEqual('#0A59F7');
      expect(ThemePalette.primaryHex('harmony', true)).assertEqual('#317AF7');
    });

    it('customHexColorNormalizationAndWcagContrast', 0, () => {
      expect(ThemePalette.normalizeHex('#abc')).assertEqual('#AABBCC');
      expect(ThemePalette.normalizeHex(' 7b5ce6 ')).assertEqual('#7B5CE6');
      expect(ThemePalette.normalizeHex('#ZZZZZZ')).assertEqual('');
      expect(ThemePalette.contrastRatio('#000000', '#FFFFFF')).assertEqual(21);

      // Even an ultra-bright yellow gets auto-calibrated to legible light & dark strong accents
      const brightEval = ThemePalette.evaluateContrast('#F7E84A');
      expect(brightEval.isValid).assertTrue();
      expect(brightEval.level).assertEqual('WARN');
      expect(brightEval.calibratedLightOnWhite >= 4.5).assertTrue();
      expect(brightEval.calibratedDarkOnDark >= 4.5).assertTrue();

      const customSettings: AppSettings = new AppSettings();
      customSettings.themeColorKey = ThemePalette.CUSTOM_KEY;
      customSettings.customThemeHex = '#2E7D32';
      const restored: AppSettings = AppSettings.fromJson(customSettings.toJson());
      expect(restored.themeColorKey).assertEqual('custom');
      expect(restored.customThemeHex).assertEqual('#2E7D32');
    });

    it('longTakeTransitionComputeInitialTransformClampsSafely', 0, () => {
      const rect: CardRectSnapshot = {
        cardId: 'rank_12',
        xVp: 16,
        yVp: 260,
        widthVp: 358,
        heightVp: 120,
        radiusVp: 14
      };
      const tf: LongTakeTransform = LongTakeTransitionManager.computeInitialTransform(rect, 390, 844, 0, 0);
      expect(tf.scaleX >= 0.24 && tf.scaleX <= 0.96).assertTrue();
      expect(tf.scaleY >= 0.14 && tf.scaleY <= 0.96).assertTrue();
      expect(tf.radiusVp).assertEqual(14);
    });
  });

  describe('BangumiHtmlParserSuite', () => {
    it('parseRakuenTopicsExtractsLiveStructure', 0, () => {
      const sampleHtml: string =
        '<ul class="topic_list">' +
        '<li id="item_group_412345" class="line_odd item_list">' +
        '<a title="班友A" class="avatar"><span style="background-image:url(\'//lain.bgm.tv/pic/user/s/000/01.jpg\')"></span></a>' +
        '<a class="title" href="/rakuen/topic/group/412345">十月新番综合讨论</a>' +
        '<small class="grey">(+58)</small>' +
        '<span class="row"><a href="/group/boring">靠谱人生茶话会</a><small class="time">...3m ago</small></span>' +
        '</li></ul>';
      const topics: RakuenTopicItem[] = HtmlParser.parseRakuenTopics(sampleHtml, ApiConstants.WEB_BASE);
      expect(topics.length).assertEqual(1);
      expect(topics[0].id).assertEqual('412345');
      expect(topics[0].topicType).assertEqual('group');
      expect(topics[0].title).assertEqual('十月新番综合讨论');
      expect(topics[0].replyCount).assertEqual(58);
      expect(topics[0].authorName).assertEqual('班友A');
      expect(topics[0].sourceName).assertEqual('靠谱人生茶话会');
      expect(topics[0].timeText).assertEqual('3m ago');
      expect(topics[0].avatarUrl).assertEqual('https://lain.bgm.tv/pic/user/s/000/01.jpg');
    });

    it('parseTopicDetailAndEpisodeRepliesSupportsSubReplies', 0, () => {
      const html: string =
        '<h1><a href="/group/boring">靠谱人生茶话会</a><br />测试主楼标题</h1>' +
        '<div class="postTopic"><span style="background-image:url(\'//lain.bgm.tv/a.jpg\')"></span>' +
        '<strong><a href="/user/op">发帖人</a></strong><small>#1 - 2026-12-26 10:00</small>' +
        '<div class="topic_content">主楼正文<br />第二行</div></div>' +
        '<div id="comment_list">' +
        '<div id="post_1001" class="row_reply"><a class="floor-anchor">#2</a> - 2026-12-26 10:05</small>' +
        '<strong><a href="/user/u1">一楼</a></strong><div class="message">主楼层回复</div></div>' +
        '<div id="post_1002" class="sub_reply_bg"><a class="floor-anchor">#2-1</a> - 2026-12-26 10:06</small>' +
        '<strong><a href="/user/u2">楼中楼</a></strong><div class="cmt_sub_content">子回复内容</div></div>' +
        '</div>';
      const detail: TopicDetailData = HtmlParser.parseTopicDetail(html, '99', 'group');
      expect(detail.groupName).assertEqual('靠谱人生茶话会');
      expect(detail.title).assertEqual('测试主楼标题');
      expect(detail.authorName).assertEqual('发帖人');
      expect(detail.replies.length).assertEqual(2);
      expect(detail.replies[0].isSubReply).assertFalse();
      expect(detail.replies[0].content).assertEqual('主楼层回复');
      expect(detail.replies[1].isSubReply).assertTrue();
      expect(detail.replies[1].content).assertEqual('子回复内容');

      const epReplies: TopicReplyItem[] = HtmlParser.parseEpisodeReplies(html);
      expect(epReplies.length).assertEqual(2);
      expect(epReplies[1].floorText).assertEqual('#2-1');
    });

    it('parseTimelineAndCommentsExtractsMetadata', 0, () => {
      const tmlHtml: string =
        '<li id="tml_98765"><span style="background-image:url(\'//lain.bgm.tv/u.jpg\')"></span>' +
        '<span class="info"><a href="/user/alice">Alice</a> 看过 ep.12 <a href="/subject/876" data-subject-name-cn="CLANNAD">CLANNAD</a></span>' +
        '<div class="quote">神回！</div><span class="titleTip">2分钟前</span></li>';
      const events: TimelineEventItem[] = HtmlParser.parseTimelineEvents(tmlHtml);
      expect(events.length).assertEqual(1);
      expect(events[0].userName).assertEqual('Alice');
      expect(events[0].subjectId).assertEqual(876);
      expect(events[0].subjectTitle).assertEqual('CLANNAD');
      expect(events[0].commentQuote).assertEqual('神回！');
      expect(events[0].timeText).assertEqual('2分钟前');

      const cmtHtml: string =
        '<div id="comment_box"><div class="item clearit" data-item-user="bob">' +
        '<span style="background-image:url(\'//lain.bgm.tv/b.jpg\')"></span>' +
        '<a href="/user/bob" class="l">Bob</a><span class="starlight stars9"></span>' +
        '<small class="grey">看过</small><small class="grey">@ 2026-12-26</small>' +
        '<p class="comment">非常感人</p></div></div>';
      const cmts: SubjectCommentItem[] = HtmlParser.parseSubjectComments(cmtHtml);
      expect(cmts.length).assertEqual(1);
      expect(cmts[0].userName).assertEqual('Bob');
      expect(cmts[0].rating).assertEqual(9);
      expect(cmts[0].statusText).assertEqual('看过');
      expect(cmts[0].content).assertEqual('非常感人');
    });
  });

  describe('BangumiDomainModelSuite', () => {
    it('subjectTitleRespectsLanguagePreference', 0, () => {
      const s: SubjectItem = new SubjectItem();
      s.nameCn = '葬送的芙莉莲';
      s.name = '葬送のフリーレン';
      expect(s.displayTitle('cn')).assertEqual('葬送的芙莉莲');
      expect(s.subTitle('cn')).assertEqual('葬送のフリーレン');
      expect(s.displayTitle('original')).assertEqual('葬送のフリーレン');
      expect(s.subTitle('original')).assertEqual('葬送的芙莉莲');
      expect(s.displayTitle('bilingual')).assertEqual('葬送的芙莉莲 / 葬送のフリーレン');
      expect(s.subTitle('bilingual')).assertEqual('');
    });

    it('episodeNumberAndActionVerbsAreAccurate', 0, () => {
      const regularEp: EpisodeItem = new EpisodeItem();
      regularEp.epType = 0;
      regularEp.epNumber = 5;
      expect(regularEp.displayNumber()).assertEqual('5');

      const spEp: EpisodeItem = new EpisodeItem();
      spEp.epType = 1;
      spEp.sort = 2;
      expect(spEp.displayNumber()).assertEqual('SP2');

      expect(SubjectTypeCode.actionVerb(SubjectTypeCode.BOOK, CollectionTypeCode.DOING)).assertEqual('在读');
      expect(SubjectTypeCode.actionVerb(SubjectTypeCode.MUSIC, CollectionTypeCode.COLLECT)).assertEqual('听过');
      expect(SubjectTypeCode.actionVerb(SubjectTypeCode.GAME, CollectionTypeCode.WISH)).assertEqual('想玩');
      expect(SubjectTypeCode.actionVerb(SubjectTypeCode.ANIME, CollectionTypeCode.COLLECT)).assertEqual('看过');
    });

    it('discoverChannelSettingsAndTitleBarHeightWork', 0, () => {
      const s: AppSettings = new AppSettings();
      expect(s.resolveFeaturedCount('sm')).assertEqual(6);
      expect(s.resolveFeaturedCount('md')).assertEqual(10);
      expect(s.resolveFeaturedCount('lg')).assertEqual(15);
      s.discoverFeaturedCountMode = '10';
      expect(s.resolveFeaturedCount('sm')).assertEqual(10);

      s.moveChannelOrder('game', -1);
      expect(s.discoverChannelOrder[1]).assertEqual('game');
      s.toggleChannelEnabled('real', false);
      expect(s.isChannelEnabled('real')).assertFalse();
      expect(s.activeOrderedChannels().indexOf('real')).assertEqual(-1);

      s.addFavoriteColor('#39c5bb');
      expect(s.favoriteCustomColors[0]).assertEqual('#39C5BB');
      s.removeFavoriteColor('#39C5BB');
      expect(s.favoriteCustomColors.indexOf('#39C5BB')).assertEqual(-1);

      expect(ImmersiveHelper.titleBarTotalHeight(40, false)).assertEqual(96);
      expect(ImmersiveHelper.titleBarTotalHeight(40, true)).assertEqual(144);
    });

    it('parseChannelAndBasicFunctionHtmlMatchesLiveSelectors', 0, () => {
      const chHtml: string =
        '<ul class="featuredItems"><div class="mainItem">' +
        '<a href="/subject/554779" title="测试注目番"><div class="image" style="background-image:url(//lain.bgm.tv/r/400/a.jpg);"></div></a>' +
        '<small class="grey">28818 人关注</small></div></ul>' +
        '<ul class="coversSmall"><li><a href="/subject/123" title="好友番"><img src="//lain.bgm.tv/f.jpg" /></a>' +
        '<p class="info"><a href="/user/bob" class="l">Bob</a> 看过</p></li></ul>' +
        '<div id="entry_list"><div class="item clearit"><p class="cover"><img src="//lain.bgm.tv/b.jpg" /></p>' +
        '<h2 class="title"><a href="/blog/888" class="l">测试日志</a></h2><div class="content">摘要正文</div>' +
        '<div class="time"><a href="/user/alice">Alice</a> · 评论 <a href="/subject/554779">测试注目番</a> · 3 回复</div></div></div>' +
        '<table class="topic_list"><tr><td><a href="/subject/topic/41958" class="l">讨论帖</a> <small class="grey">(+11)</small>' +
        '<small class="feed"><a href="/subject/554779">"测试注目番"</a></small></td>' +
        '<td align="right"><a href="/user/u1">默</a><small class="grey">2026-12-27</small></td></tr></table>' +
        '<a href="/anime/tag/TV" class="l level8">TV</a>';
      const ch: ChannelPageData = HtmlParser.parseChannelPage(chHtml, 'anime');
      expect(ch.rank.length).assertEqual(1);
      expect(ch.rank[0].subjectId).assertEqual(554779);
      expect(ch.friends.length).assertEqual(1);
      expect(ch.friends[0].userName).assertEqual('Bob');
      expect(ch.blogs.length).assertEqual(1);
      expect(ch.blogs[0].title).assertEqual('测试日志');
      expect(ch.discuss.length).assertEqual(1);
      expect(ch.discuss[0].replyCount).assertEqual(11);
      expect(ch.tags.length).assertEqual(1);
      expect(ch.tags[0].name).assertEqual('TV');

      const catHtml: string =
        '<div id="timeline"><ul><li id="item_17538" class="clearit tml_item index-item">' +
        '<span style="background-image:url(\'//lain.bgm.tv/u.jpg\')"></span>' +
        '<span class="num">216</span><a href="/index/17538"><h3>精选动画目录</h3></a>' +
        '<span class="time tip_i"><a href="/user/u">无颜</a><span class="tip_j">2024-9-7</span></span></li></ul></div>';
      const cats: CatalogItem[] = HtmlParser.parseCatalogList(catHtml);
      expect(cats.length).assertEqual(1);
      expect(cats[0].itemCount).assertEqual(216);

      const grpHtml: string =
        '<ul class="groupsLarge"><li><a href="/group/boring" title="靠谱人生茶话会">' +
        '<img src="//lain.bgm.tv/g.jpg">靠谱人生茶话会</a><small class="feed">16393 位成员</small></li></ul>';
      const grps: GroupItem[] = HtmlParser.parseGroupList(grpHtml);
      expect(grps.length).assertEqual(1);
      expect(grps[0].slug).assertEqual('boring');

      const ybHtml: string =
        '<div class="section-title rate-section-title"><span>年度口碑榜</span><small>TOP ANIME</small></div>' +
        '<ul class="rate-grid"><li class="rate-item"><a href="/subject/432776">' +
        '<img data-src="//lain.bgm.tv/y.jpg" /></a><span class="rate-title">示例作品</span>' +
        '<span class="rate-rank">#12</span></li></ul>';
      const ybs: YearbookSection[] = HtmlParser.parseYearbook(ybHtml);
      expect(ybs.length).assertEqual(1);
      expect(ybs[0].items[0].subjectId).assertEqual(432776);
      expect(ybs[0].items[0].rankText).assertEqual('#12');
    });

    it('detailParsersCacheKeyAndImmediateScrollHideWork', 0, () => {
      const blogHtml: string =
        '<h1>日志测试标题</h1><div id="entry_content" class="content">第一段<br />第二段</div>' +
        '<div id="comment_list"><div id="post_1" class="row_reply"><a class="floor-anchor">#1</a> - 2026-12-27</small>' +
        '<strong><a href="/user/u1">评论者</a></strong><div class="message">不错！</div></div></div>';
      const blog: BlogDetailData = HtmlParser.parseBlogDetail(blogHtml, '384968');
      expect(blog.title).assertEqual('日志测试标题');
      expect(blog.replies.length).assertEqual(1);

      const grpHtml: string =
        '<h1>靠谱人生茶话会</h1><div class="grp_box"><img src="//lain.bgm.tv/g.jpg" />' +
        '<span class="tip">茶话会简介</span></div></div>' +
        '<table class="topic_list"><tr class="topic even"><td class="subject">' +
        '<a href="/group/topic/479364" class="l">测试小组帖</a></td>' +
        '<td class="author"><a href="/user/a">作者A</a></td><td class="posts">22</td>' +
        '<td class="lastpost"><small class="time">2026-12-27</small></td></tr></table>';
      const grp: GroupDetailData = HtmlParser.parseGroupDetail(grpHtml, 'boring');
      expect(grp.name).assertEqual('靠谱人生茶话会');
      expect(grp.topics.length).assertEqual(1);
      expect(grp.topics[0].replyCount).assertEqual(22);

      const catHtml: string =
        '<h1>目录标题</h1><ul id="browserItemList"><li id="item_1234">' +
        '<img src="//lain.bgm.tv/c.jpg" /><a href="/subject/1234" class="l">条目名</a>' +
        '<small class="grey">Orig</small></li></ul>';
      const cat: CatalogDetailData = HtmlParser.parseCatalogDetail(catHtml, '999');
      expect(cat.title).assertEqual('目录标题');
      expect(cat.subjects.length).assertEqual(1);
      expect(cat.subjects[0].id).assertEqual(1234);

      const sanitizedKey: string = ResponseCacheStore.sanitizeKey('tag_sub_anime/科幻:test');
      const expectedHash: string = ResponseCacheStore.hashHex8('tag_sub_anime/科幻:test');
      expect(sanitizedKey).assertEqual(`tag_sub_anime____test_${expectedHash}`);
      expect(ResponseCacheStore.sanitizeKey('discover_calendar')).assertEqual('discover_calendar');

      const detector: ScrollHideDetector = new ScrollHideDetector();
      let lastHidden: boolean = false;
      detector.onDidScroll(8, 12, (h: boolean) => {
        lastHidden = h;
      });
      expect(lastHidden).assertTrue();
      detector.onDidScroll(-6, 6, (h: boolean) => {
        lastHidden = h;
      });
      expect(lastHidden).assertFalse();
    });

    it('spacingTokensAndSubjectBoardAnitabiParsersWork', 0, () => {
      expect(DesignTokens.pageMargin('sm')).assertEqual(16);
      expect(DesignTokens.pageMargin('md')).assertEqual(24);
      expect(DesignTokens.pageMargin('lg')).assertEqual(32);
      const defSettings: AppSettings = new AppSettings();
      expect(defSettings.listSpace()).assertEqual(12);
      expect(defSettings.cardPadding()).assertEqual(16);

      const boardHtml: string =
        '<div id="entry_list" class="entry-list"><div class="item clearit">' +
        '<p class="cover"><img src="//lain.bgm.tv/pic/user/l/icon.jpg" /></p>' +
        '<h2 class="title"><a href="/blog/384126" class="l">万字解析</a></h2>' +
        '<div class="content"><a href="/blog/384126">前言正文</a></div>' +
        '<div class="time"><a href="/user/999290" class="l">贤者</a> · 2026-12-10 00:21 · 2 回复</div></div></div>' +
        '<a name="subject_board"></a><table class="topic_list"><tbody>' +
        '<tr class="odd"><td class="subject"><a href="/subject/topic/29079" class="l">讨论标题</a></td>' +
        '<td><a href="/user/759949">二次元大王</a></td>' +
        '<td align="right"><small class="grey">284 replies</small></td>' +
        '<td align="right"><small class="grey">2024-3-25</small></td></tr></tbody></table>';
      const blogs: ChannelBlogItem[] = HtmlParser.parseSubjectBlogs(boardHtml);
      expect(blogs.length).assertEqual(1);
      expect(blogs[0].id).assertEqual('384126');
      expect(blogs[0].authorName).assertEqual('贤者');
      expect(blogs[0].timeText).assertEqual('2026-12-10 00:21');
      expect(blogs[0].replyText).assertEqual('2 回复');

      const topics: SubjectTopicItem[] = HtmlParser.parseSubjectTopics(boardHtml);
      expect(topics.length).assertEqual(1);
      expect(topics[0].topicId).assertEqual('29079');
      expect(topics[0].authorName).assertEqual('二次元大王');
      expect(topics[0].replyCount).assertEqual(284);
      expect(topics[0].timeText).assertEqual('2024-3-25');

      const pt: AnitabiPointItem = new AnitabiPointItem();
      pt.name = '蒼月草花海';
      pt.cn = '苍月草花海';
      pt.ep = 2;
      pt.seconds = 125;
      expect(pt.displayName()).assertEqual('苍月草花海');
      expect(pt.epLabel()).assertEqual('EP.2 · 2:05');

      const std: number = SubjectDetailViewModel.computeStdDev([
        new RatingBucket(10, 5, 1),
        new RatingBucket(8, 5, 1)
      ]);
      expect(Math.abs(std - 1.0) < 0.001).assertTrue();
      expect(SubjectDetailViewModel.controversyLabel(std)).assertEqual('共识极高');
      expect(SubjectDetailViewModel.controversyLabel(1.30)).assertEqual('口碑稳定');
      expect(SubjectDetailViewModel.controversyLabel(1.90)).assertEqual('争议较大');
    });

    it('newSettingsRoundtripAndGridHelpersWork', 0, () => {
      // ThemePalette strips #AARRGGBB from HdsColorPicker
      expect(ThemePalette.normalizeHex('#FFFF0000')).assertEqual('#FF0000');
      expect(ThemePalette.normalizeHex('#8039c5bb')).assertEqual('#39C5BB');
      expect(ThemePalette.normalizeHex('#abc')).assertEqual('#AABBCC');

      // TimeFormatHelper relative & absolute formatting
      const fixedNow: number = new Date(2026, 11, 28, 16, 0, 0, 0).getTime();
      expect(TimeFormatHelper.formatDisplayTime('1d 2h ago', 'relative', fixedNow)).assertEqual('1天前');
      expect(TimeFormatHelper.formatDisplayTime('2d 14h ago', 'relative', fixedNow)).assertEqual('2天前');
      expect(TimeFormatHelper.formatDisplayTime('1d 2h ago', 'absolute', fixedNow)).assertEqual('2026-12-27 14:00');
      expect(TimeFormatHelper.formatDisplayTime('2026-12-26 18:41', 'relative', fixedNow)).assertEqual('1天前');
      expect(TimeFormatHelper.formatDisplayTime('2026-12-26 18:41', 'absolute', fixedNow)).assertEqual('2026-12-26 18:41');
      expect(TimeFormatHelper.formatDisplayTime('2024-2-14', 'relative', fixedNow)).assertEqual('2024-02-14');

      // AppSettings basic nav grid editor (remove, min-1 guard, add, move, reset)
      const s: AppSettings = new AppSettings();
      expect(s.activeOrderedBasicNav().length).assertEqual(10);
      expect(s.removeBasicNav('timeline')).assertTrue();
      expect(s.isBasicNavEnabled('timeline')).assertFalse();
      expect(s.activeOrderedBasicNav().length).assertEqual(9);
      s.moveBasicNav('new_season', -1);
      expect(s.activeOrderedBasicNav()[0]).assertEqual('new_season');
      s.addBasicNav('timeline');
      expect(s.isBasicNavEnabled('timeline')).assertTrue();
      expect(s.activeOrderedBasicNav()[9]).assertEqual('timeline');

      // Keep at least 1 basic nav entry
      const allKeys: string[] = s.activeOrderedBasicNav().slice();
      for (let i: number = 0; i < allKeys.length - 1; i++) {
        s.removeBasicNav(allKeys[i]);
      }
      expect(s.activeOrderedBasicNav().length).assertEqual(1);
      expect(s.removeBasicNav(s.activeOrderedBasicNav()[0])).assertFalse();
      s.resetBasicNav();
      expect(s.activeOrderedBasicNav().length).assertEqual(10);

      // Subject section order/toggle & all 14 new preferences roundtrip
      s.subjectSummaryLines = 8;
      s.subjectBlogPreviewCount = 5;
      s.subjectTopicPreviewCount = 6;
      s.subjectCommentPreviewCount = 2;
      s.toggleSubjectSection('anitabi', false);
      s.moveSubjectSection('comments', -1);
      s.subjectPostOpenMode = 'page';
      s.showSubjectSwipeHint = false;
      s.readerFontScale = 1.12;
      s.timeDisplayMode = 'absolute';
      s.rememberLastTab = true;
      s.defaultSheetDetent = 'medium';
      s.reduceMotion = true;
      s.connectTimeoutSec = 30;
      s.readTimeoutSec = 40;
      s.wifiOnlySilentRefresh = true;
      s.cacheFreshMinutes = 60;
      s.clearFavoriteColors();

      const restored: AppSettings = AppSettings.fromJson(s.toJson());
      expect(restored.subjectSummaryLines).assertEqual(8);
      expect(restored.subjectBlogPreviewCount).assertEqual(5);
      expect(restored.subjectTopicPreviewCount).assertEqual(6);
      expect(restored.subjectCommentPreviewCount).assertEqual(2);
      expect(restored.isSubjectSectionEnabled('anitabi')).assertFalse();
      expect(restored.subjectSectionOrder[5]).assertEqual('comments');
      expect(restored.subjectPostOpenMode).assertEqual('page');
      expect(restored.showSubjectSwipeHint).assertFalse();
      expect(restored.readerFontScale).assertEqual(1.12);
      expect(restored.timeDisplayMode).assertEqual('absolute');
      expect(restored.rememberLastTab).assertTrue();
      expect(restored.isMediumSheetDefault()).assertTrue();
      expect(restored.reduceMotion).assertTrue();
      expect(restored.connectTimeoutSec).assertEqual(30);
      expect(restored.readTimeoutSec).assertEqual(40);
      expect(restored.wifiOnlySilentRefresh).assertTrue();
      expect(restored.cacheFreshMinutes).assertEqual(60);
      expect(restored.favoriteCustomColors.length).assertEqual(0);
      expect(restored.scaledReaderFont(15)).assertEqual(17);

      // Settings-only JSON export omits tracked progress and search history
      const settingsOnlyJson: string = BackupCodec.buildSettingsOnlyJson(restored);
      const parsedOnly: BackupPayload | null = BackupCodec.parseBackupJson(settingsOnlyJson);
      expect(parsedOnly !== null).assertTrue();
      if (parsedOnly !== null) {
        expect(parsedOnly.settings !== undefined).assertTrue();
        expect(parsedOnly.localTracked === undefined).assertTrue();
        expect(parsedOnly.searchHistory === undefined).assertTrue();
      }

      // HttpClient timeouts clamping
      HttpClient.setTimeouts(30, 40);
      expect(HttpClient.getConnectTimeoutMs()).assertEqual(30000);
      expect(HttpClient.getReadTimeoutMs()).assertEqual(40000);
      HttpClient.setTimeouts(1, 200);
      expect(HttpClient.getConnectTimeoutMs()).assertEqual(5000);
      expect(HttpClient.getReadTimeoutMs()).assertEqual(90000);
      HttpClient.setTimeouts(15, 20);

      // Cache refresh skip helper
      expect(ImmersiveHelper.shouldSkipBackgroundRefresh(false, true, 60, 1)).assertFalse();
      expect(ImmersiveHelper.shouldSkipBackgroundRefresh(true, false, 60, 30)).assertTrue();
      expect(ImmersiveHelper.shouldSkipBackgroundRefresh(true, false, 60, 90)).assertFalse();
      expect(ImmersiveHelper.shouldSkipBackgroundRefresh(true, false, 0, 5)).assertFalse();
    });

    it('paginationReviewsAndFullBoardTopicsParseCorrectly', 0, () => {
      const p1Html: string =
        '<div class="page_inner"><strong class="p_cur">1</strong>' +
        '<a href="/subject/400602/reviews/2.html" class="p">2</a>' +
        '<a href="/subject/400602/reviews/2.html" class="p">&rsaquo;&rsaquo;</a>' +
        '<a href="/subject/400602/reviews/30.html" class="p">&rsaquo;|</a>' +
        '<span class="p_edge">(&nbsp;1&nbsp;/&nbsp;30&nbsp;)</span></div>';
      const p1: PaginationInfo = HtmlParser.parsePaginationInfo(p1Html);
      expect(p1.currentPage).assertEqual(1);
      expect(p1.totalPages).assertEqual(30);
      expect(p1.hasMore).assertTrue();

      const pLastHtml: string =
        '<div class="page_inner"><a href="/subject/400602/reviews/29.html" class="p">29</a>' +
        '<strong class="p_cur">30</strong>' +
        '<span class="p_edge">(&nbsp;30&nbsp;/&nbsp;30&nbsp;)</span></div>';
      const pLast: PaginationInfo = HtmlParser.parsePaginationInfo(pLastHtml);
      expect(pLast.currentPage).assertEqual(30);
      expect(pLast.totalPages).assertEqual(30);
      expect(pLast.hasMore).assertFalse();

      const pEmpty: PaginationInfo = HtmlParser.parsePaginationInfo('<div id="tmlPager"> </div>');
      expect(pEmpty.currentPage).assertEqual(1);
      expect(pEmpty.totalPages).assertEqual(1);
      expect(pEmpty.hasMore).assertFalse();

      const pTmlNext: PaginationInfo = HtmlParser.parsePaginationInfo(
        '<div id="tmlPager"><a href="/timeline?page=2&amp;ajax=1" class="p">下一页</a></div>'
      );
      expect(pTmlNext.hasMore).assertTrue();
      expect(pTmlNext.totalPages >= 2).assertTrue();

      // Real-structure /subject/{id}/reviews HTML without topic_list
      const reviewsHtml: string =
        '<div id="entry_list" class="entry-list">' +
        '<div class="item clearit"><p class="cover"><img src="//lain.bgm.tv/pic/user/l/01.jpg" /></p>' +
        '<h2 class="title"><a href="/blog/367387" class="l">长评一</a></h2>' +
        '<div class="content">正文摘要一</div>' +
        '<div class="time"><a href="/user/u1" class="l">作者甲</a> · 2026-11-27 01:38 · 4 回复</div></div>' +
        '<div class="item clearit"><p class="cover"><img src="//lain.bgm.tv/pic/user/l/02.jpg" /></p>' +
        '<h2 class="title"><a href="/blog/367388" class="l">长评二</a></h2>' +
        '<div class="content">正文摘要二</div>' +
        '<div class="time"><a href="/user/u2" class="l">作者乙</a> · 2026-11-28 12:00 · 0 回复</div></div>' +
        '</div>' + p1Html;
      const revBlogs: ChannelBlogItem[] = HtmlParser.parseBlogList(reviewsHtml, ApiConstants.WEB_BASE, 40);
      expect(revBlogs.length).assertEqual(2);
      expect(revBlogs[0].id).assertEqual('367387');
      expect(revBlogs[0].authorName).assertEqual('作者甲');
      expect(revBlogs[1].id).assertEqual('367388');
      expect(revBlogs[1].replyText).assertEqual('0 回复');

      // Multi-row /board HTML (>20 topics) with unlimited maxItems=0
      let boardRows: string = '';
      for (let i: number = 1; i <= 25; i++) {
        boardRows += `<tr class="odd"><td class="subject"><a href="/subject/topic/${50000 + i}" class="l">讨论帖${i}</a></td>` +
          `<td><a href="/user/u${i}">用户${i}</a></td>` +
          `<td align="right"><small class="grey">${i} replies</small></td>` +
          `<td align="right"><small class="grey">2026-12-01</small></td></tr>`;
      }
      const fullBoardHtml: string = `<table class="topic_list"><tbody>${boardRows}</tbody></table>`;
      expect(HtmlParser.parseSubjectTopics(fullBoardHtml).length).assertEqual(20);
      const allTopics: SubjectTopicItem[] = HtmlParser.parseSubjectTopics(fullBoardHtml, ApiConstants.WEB_BASE, 0);
      expect(allTopics.length).assertEqual(25);
      expect(allTopics[24].topicId).assertEqual('50025');
      expect(allTopics[24].replyCount).assertEqual(25);
    });

    it('capsuleCategoriesAndExtendedTimelineParserWork', 0, () => {
      // Exact 10 confirmed categories in order
      expect(CAPSULE_CATEGORY_OPTIONS.length).assertEqual(10);
      const expectedKeys: string[] = [
        'all', 'say', 'subject', 'progress', 'blog', 'mono', 'relation', 'group', 'wiki', 'index'
      ];
      const expectedLabels: string[] = [
        '全部', '吐槽', '收藏', '进度', '日志', '人物', '好友', '小组', '维基', '目录'
      ];
      for (let i: number = 0; i < expectedKeys.length; i++) {
        expect(CAPSULE_CATEGORY_OPTIONS[i].key).assertEqual(expectedKeys[i]);
        expect(CAPSULE_CATEGORY_OPTIONS[i].label).assertEqual(expectedLabels[i]);
      }
      expect(normalizeCapsuleCategory('mono')).assertEqual('mono');
      expect(normalizeCapsuleCategory(' invalid_cat ')).assertEqual('all');

      // Rich timeline HTML across categories including nested spans, double-quoted url, API footer, info_sub plain URL
      const richHtml: string =
        '<ul id="tml">' +
        // 1. blog with info_sub and double-quoted avatar url
        '<li id="tml_101" class="clearit tml_item" data-item-user="u_blog">' +
        '<span class="avatar"><span style="background-image: url(&quot;//lain.bgm.tv/pic/user/l/blog.jpg&quot;)"></span></span>' +
        '<span class="info clearit"><a href="https://bgm.tv/user/u_blog" class="l">写手</a> 发表了新日志：' +
        '<a href="https://bgm.tv/blog/385085" class="l">木头风纪委员</a>' +
        '<div class="info_sub"><span class="tip_j">日志摘要文字</span></div>' +
        '<div class="post_actions date"><span class="titleTip">1小时前</span> · web</div></span></li>' +
        // 2. character with nested span & portrait image
        '<li id="tml_102" class="clearit tml_item" data-item-user="u_crt">' +
        '<span class="avatar"><span style="background-image: url(\'//lain.bgm.tv/pic/user/l/c.jpg\')"></span></span>' +
        '<span class="info clearit"><a href="/character/194"><img src="//lain.bgm.tv/pic/crt/s/194.jpg" class="rr" /></a>' +
        '<a href="https://bgm.tv/user/u_crt" class="l"><span>角色控</span></a> 收藏了角色 ' +
        '<a href="https://bgm.tv/character/194" class="l">九鳳院紫</a>' +
        '<div class="post_actions date"><span class="titleTip">10分钟前</span> · mobile</div></span></li>' +
        // 3. person
        '<li id="tml_103" class="clearit tml_item" data-item-user="u_prsn">' +
        '<span class="info clearit"><a href="/person/23226"><img src="//lain.bgm.tv/pic/crt/s/23226_prsn.jpg" class="rr" /></a>' +
        '<a href="https://bgm.tv/user/u_prsn" class="l">声优党</a> 收藏了人物 ' +
        '<a href="https://bgm.tv/person/23226" class="l">長谷川哲也</a>' +
        '<div class="post_actions date"><span class="titleTip">9分钟前</span></div></span></li>' +
        // 4. relation (target avatar link appears BEFORE actor link!)
        '<li id="tml_104" class="clearit tml_item" data-item-user="405991">' +
        '<span class="info clearit"><a href="https://bgm.tv/user/evergarden666" class="l rr">' +
        '<span class="cover"><img src="//lain.bgm.tv/pic/user/l/805845.jpg" /></span></a>' +
        '<a href="https://bgm.tv/user/405991" class="l">野原橘子</a> 将 ' +
        '<a href="https://bgm.tv/user/evergarden666" class="l">永恒花园</a> 加为了好友' +
        '<div class="post_actions date"><span class="titleTip">5分钟前</span> · web</div></span></li>' +
        // 5. group with icon image wrapper before actor
        '<li id="tml_105" class="clearit tml_item" data-item-user="u_grp">' +
        '<span class="info clearit"><a href="https://bgm.tv/group/dev" class="l">' +
        '<img src="//lain.bgm.tv/pic/icon/m/4180.jpg" class="rr" /></a>' +
        '<a href="https://bgm.tv/user/u_grp" class="l">开发者</a> 加入了 ' +
        '<a href="https://bgm.tv/group/dev" class="l">番组开发</a> 小组' +
        '<div class="info_sub"><span class="tip_j"></span></div>' +
        '<div class="post_actions date"><span class="titleTip">18分钟前</span></div></span></li>' +
        // 6. index whose info_sub contains a plain-text blog URL (must stay catalog!)
        '<li id="tml_106" class="clearit tml_item" data-item-user="u_idx">' +
        '<span class="info clearit"><a href="https://bgm.tv/user/u_idx" class="l">橘子</a> 创建了新目录：' +
        '<a href="https://bgm.tv/index/107798" class="l">2003年2月</a>' +
        '<div class="info_sub"><span class="tip_j">总目录：https://bangumi.tv/blog/384231</span></div>' +
        '<div class="post_actions date"><span class="titleTip">5分钟前</span></div></span></li>' +
        // 7. wiki progress with API footer link (/group/topic/366561 must be ignored!)
        '<li id="tml_107" class="clearit tml_item" data-item-user="u_wiki">' +
        '<span class="info clearit"><a href="https://bgm.tv/user/u_wiki" class="l">编辑君</a> 添加了新唱片 ' +
        '<a href="https://bgm.tv/subject/742656" class="l">OST</a>' +
        '<div class="card"><a href="https://bgm.tv/subject/742656"><img src="//lain.bgm.tv/r/200/pic/cover/l/742656.jpg" /></a></div>' +
        '<div class="post_actions date"><span class="titleTip">10秒前</span> · <small class="grey"><a href="/group/topic/366561">API</a></small></div></span></li>' +
        // 8. say status
        '<li id="tml_108" class="clearit tml_item" data-item-user="u_say">' +
        '<span class="info clearit"><a href="https://bgm.tv/user/u_say" class="l">K联</a> ' +
        '<p class="status">今天天气不错</p>' +
        '<div class="post_actions date"><a href="https://bgm.tv/user/u_say/timeline/status/108">回复</a> · <span class="titleTip">4分钟前</span></div></span></li>' +
        '</ul><div id="tmlPager"><a href="/timeline?page=2" class="p">下一页</a></div>';

      const page: TimelinePageData = HtmlParser.parseTimelinePage(richHtml);
      expect(page.items.length).assertEqual(8);
      expect(page.hasMore).assertTrue();

      expect(page.items[0].eventKind).assertEqual('blog');
      expect(page.items[0].userAvatar).assertEqual('https://lain.bgm.tv/pic/user/m/blog.jpg');
      expect(page.items[0].blogId).assertEqual(385085);
      expect(page.items[0].blogTitle).assertEqual('木头风纪委员');
      expect(page.items[0].commentQuote).assertEqual('日志摘要文字');
      expect(page.items[0].webUrl).assertEqual('https://bgm.tv/blog/385085');

      expect(page.items[1].eventKind).assertEqual('character');
      expect(page.items[1].characterId).assertEqual(194);
      expect(page.items[1].userName).assertEqual('角色控');
      expect(page.items[1].eventImage).assertEqual('https://lain.bgm.tv/pic/crt/s/194.jpg');

      expect(page.items[2].eventKind).assertEqual('person');
      expect(page.items[2].personId).assertEqual(23226);
      expect(page.items[2].eventImage).assertEqual('https://lain.bgm.tv/pic/crt/s/23226_prsn.jpg');

      expect(page.items[3].eventKind).assertEqual('relation');
      expect(page.items[3].userName).assertEqual('野原橘子');
      expect(page.items[3].targetUserId).assertEqual('evergarden666');
      expect(page.items[3].targetUserName).assertEqual('永恒花园');
      expect(page.items[3].eventImage).assertEqual('https://lain.bgm.tv/pic/user/m/805845.jpg');

      expect(page.items[4].eventKind).assertEqual('group');
      expect(page.items[4].groupSlug).assertEqual('dev');
      expect(page.items[4].groupName).assertEqual('番组开发');
      expect(page.items[4].eventImage).assertEqual('https://lain.bgm.tv/pic/icon/m/4180.jpg');

      expect(page.items[5].eventKind).assertEqual('catalog');
      expect(page.items[5].catalogId).assertEqual(107798);
      expect(page.items[5].catalogTitle).assertEqual('2003年2月');
      expect(page.items[5].blogId === undefined).assertTrue();

      expect(page.items[6].eventKind).assertEqual('wiki');
      expect(page.items[6].subjectId).assertEqual(742656);
      expect(page.items[6].topicId === undefined).assertTrue();
      expect(page.items[6].subjectCover).assertEqual('https://lain.bgm.tv/pic/cover/c/742656.jpg');

      expect(page.items[7].eventKind).assertEqual('say');
      expect(page.items[7].actionText).assertEqual('吐槽');
      expect(page.items[7].commentQuote).assertEqual('今天天气不错');
    });

    it('selfTimelineGuestGuardsAndMultiTargetParsingWork', 0, () => {
      // Guest fallback detection (expired/invalid Cookie returns HTTP 200 global timeline)
      const guestHtml: string =
        '<div class="idBadgerNeue"><div class="guest"><a href="https://bgm.tv/login" class="guest login">登录</a></div></div>' +
        '<h1>所有人的时间胶囊 / 时空管理局</h1>';
      expect(HtmlParser.isGuestTimelineHtml(guestHtml)).assertTrue();
      expect(HtmlParser.isGuestTimelineHtml('<h1>所有人的时间胶囊</h1>')).assertTrue();
      expect(HtmlParser.isGuestTimelineHtml('<div id="timeline"><ul></ul></div>')).assertFalse();

      // User not found detection (HTTP 200 notice page) vs valid empty ajax=1 fragment
      const notFoundHtml: string =
        '<html><body><div id="colunmNotice"><div class="message"><p class="text">数据库中没有查询到该用户的信息</p></div></div></body></html>';
      expect(HtmlParser.isUserNotFoundHtml(notFoundHtml)).assertTrue();
      expect(HtmlParser.isUserNotFoundHtml('<html><body><div id="header"></div></body></html>')).assertTrue();
      expect(HtmlParser.isUserNotFoundHtml('<template id="likes_reaction_grid_item"></template>')).assertFalse();

      // Self profile timeline: info_full omits actor avatar/link; relation must NOT swap target friend into actor
      const selfActor: TimelineActorHint = {
        id: 'sai',
        name: 'Sai',
        avatar: '//lain.bgm.tv/pic/user/l/sai.jpg'
      };
      const selfHtml: string =
        '<div id="timeline"><h4 class="Header">2026-10-31</h4><ul>' +
        '<li id="tml_201" class="clearit tml_item" data-item-user="">' +
        '<span class="info_full clearit"><a href="https://bgm.tv/user/py" class="l rr">' +
        '<span class="cover"><img src="//lain.bgm.tv/pic/user/l/577192.jpg" /></span></a>' +
        '将 <a href="https://bgm.tv/user/py" class="l">束雨出云</a> 加为了好友' +
        '<div class="post_actions date"><span class="titleTip">1年2月前</span> · mobile</div></span></li>' +
        '<li id="tml_202" class="clearit tml_item" data-item-user="">' +
        '<span class="info_full clearit"><a href="/character/194"><img src="//lain.bgm.tv/pic/crt/s/194.jpg" class="rr" /></a>' +
        '收藏了角色 <a href="https://bgm.tv/character/194" class="l">九鳳院紫</a>' +
        '<div class="post_actions date"><span class="titleTip">2天前</span></div></span></li>' +
        '</ul><div id="tmlPager"><div class="page_inner"><a href="/user/sai/timeline?page=2" class="p">下一页 &rsaquo;&rsaquo;</a></div></div></div>';
      const selfPage: TimelinePageData = HtmlParser.parseTimelinePage(selfHtml, ApiConstants.WEB_BASE, true, selfActor);
      expect(selfPage.items.length).assertEqual(2);
      expect(selfPage.hasMore).assertTrue();
      expect(selfPage.items[0].userName).assertEqual('Sai');
      expect(selfPage.items[0].userAvatar).assertEqual('https://lain.bgm.tv/pic/user/m/sai.jpg');
      expect(selfPage.items[0].eventKind).assertEqual('relation');
      expect(selfPage.items[0].targetUserId).assertEqual('py');
      expect(selfPage.items[0].targetUserName).assertEqual('束雨出云');
      expect(selfPage.items[1].userName).assertEqual('Sai');
      expect(selfPage.items[1].eventKind).assertEqual('character');
      expect(selfPage.items[1].targets !== undefined).assertTrue();
      if (selfPage.items[1].targets !== undefined) {
        expect(selfPage.items[1].targets.length).assertEqual(1);
        expect(selfPage.items[1].targets[0].title).assertEqual('九鳳院紫');
        expect(selfPage.items[1].targets[0].image).assertEqual('https://lain.bgm.tv/pic/crt/s/194.jpg');
      }

      // Multi-target mono (3 characters + div.imgs) + multi-target group (2 groups + div.imgs) + multi-target relation (username vs UID) + API footer ignored
      const multiHtml: string =
        '<ul>' +
        '<li id="tml_301" class="clearit tml_item" data-item-user="884212">' +
        '<span class="info clearit"><a href="https://bgm.tv/user/884212" class="l">zouken</a> 收藏了 ' +
        '<a href="https://bgm.tv/character/176240" class="l">雾宁·侦探</a>、' +
        '<a href="https://bgm.tv/character/227816" class="l">紺野沙知子</a>、' +
        '<a href="https://bgm.tv/character/227959" class="l">汀思黎·优等生</a> 3个人物 ' +
        '<div class="imgs">' +
        '<a href="https://bgm.tv/character/176240" class="grid"><img src="//lain.bgm.tv/pic/crt/g/176240.jpg" /></a>' +
        '<a href="https://bgm.tv/character/227816" class="grid"><img src="//lain.bgm.tv/pic/crt/g/227816.jpg" /></a>' +
        '<a href="https://bgm.tv/character/227959" class="grid"><img src="//lain.bgm.tv/pic/crt/g/227959.jpg" /></a>' +
        '</div><div class="post_actions date"><span class="titleTip">1分前</span> · <small class="grey"><a href="/group/topic/366561">API</a></small></div></span></li>' +
        '<li id="tml_302" class="clearit tml_item" data-item-user="892144">' +
        '<span class="info clearit"><a href="https://bgm.tv/user/892144" class="l">安和氿</a> 加入了 ' +
        '<a href="https://bgm.tv/group/boring" class="l">靠谱人生茶话会</a>、' +
        '<a href="https://bgm.tv/group/fillgrids" class="l">补旧番</a> 2 个小组' +
        '<div class="imgs">' +
        '<a href="https://bgm.tv/group/boring"><img src="//lain.bgm.tv/pic/icon/m/364.jpg" /></a>' +
        '<a href="https://bgm.tv/group/fillgrids"><img src="//lain.bgm.tv/pic/icon/m/651.jpg" /></a>' +
        '</div><div class="post_actions date"><span class="titleTip">2分前</span></div></span></li>' +
        '<li id="tml_303" class="clearit tml_item" data-item-user="a_user">' +
        '<span class="info clearit"><a href="https://bgm.tv/user/a_user" class="l">用户甲</a> 将 ' +
        '<a href="https://bgm.tv/user/flyfly" class="l">一只小灰机</a>、' +
        '<a href="https://bgm.tv/user/646645" class="l">Fasir</a> 2位成员加为了好友' +
        '<div class="imgs">' +
        '<a href="https://bgm.tv/user/1031952"><img src="//lain.bgm.tv/pic/user/l/1031952.jpg" /></a>' +
        '<a href="https://bgm.tv/user/646645"><img src="//lain.bgm.tv/pic/user/l/646645.jpg" /></a>' +
        '</div><div class="post_actions date"><span class="titleTip">3分前</span></div></span></li>' +
        '</ul>';
      const multiItems: TimelineEventItem[] = HtmlParser.parseTimelineEvents(multiHtml);
      expect(multiItems.length).assertEqual(3);
      expect(multiItems[0].topicId === undefined).assertTrue();
      const monoTargets: TimelineTargetItem[] = multiItems[0].targets ?? [];
      expect(monoTargets.length).assertEqual(3);
      expect(monoTargets[0].title).assertEqual('雾宁·侦探');
      expect(monoTargets[0].image).assertEqual('https://lain.bgm.tv/pic/crt/g/176240.jpg');
      expect(monoTargets[2].id).assertEqual(227959);
      expect(monoTargets[2].image).assertEqual('https://lain.bgm.tv/pic/crt/g/227959.jpg');

      const grpTargets: TimelineTargetItem[] = multiItems[1].targets ?? [];
      expect(grpTargets.length).assertEqual(2);
      expect(grpTargets[0].slug).assertEqual('boring');
      expect(grpTargets[0].title).assertEqual('靠谱人生茶话会');
      expect(grpTargets[1].slug).assertEqual('fillgrids');
      expect(grpTargets[1].image).assertEqual('https://lain.bgm.tv/pic/icon/m/651.jpg');

      const relTargets: TimelineTargetItem[] = multiItems[2].targets ?? [];
      expect(relTargets.length).assertEqual(2);
      expect(relTargets[0].slug).assertEqual('flyfly');
      expect(relTargets[0].image).assertEqual('https://lain.bgm.tv/pic/user/m/1031952.jpg');
      expect(relTargets[1].slug).assertEqual('646645');
      expect(relTargets[1].image).assertEqual('https://lain.bgm.tv/pic/user/m/646645.jpg');
    });

    it('sessionResponsiveBreakpointsSheetAndCutoutHelpersWork', 0, () => {
      const store: AppSessionStore = new AppSessionStore();

      // Portrait phone (sm, tall)
      store.updateWindowSize(365, 809);
      expect(store.windowWidthVp).assertEqual(365);
      expect(store.windowHeightVp).assertEqual(809);
      expect(store.breakpoint).assertEqual('sm');
      expect(store.windowBreakpoint).assertEqual('sm');
      expect(store.heightBreakpoint).assertEqual('lg');
      expect(store.contentWidthVp).assertEqual(365);
      expect(store.contentBreakpoint).assertEqual('sm');
      expect(store.isShortHeight()).assertFalse();
      expect(store.isContentWide()).assertFalse();
      expect(store.isContentLarge()).assertFalse();
      expect(store.hasBottomTabBar()).assertTrue();
      expect(store.isSubjectDualPane()).assertFalse();
      expect(store.sheetPreferType(false)).assertEqual(SheetType.BOTTOM);
      expect(store.sheetPreferType(true)).assertEqual(SheetType.BOTTOM);

      // Foldable md (Mate X8 inner 749x776 -> md width, md height, dual-pane >= 720, bottom tab bar kept)
      store.updateWindowSize(749, 776);
      expect(store.windowBreakpoint).assertEqual('md');
      expect(store.heightBreakpoint).assertEqual('md');
      expect(store.isShortHeight()).assertFalse();
      expect(store.isContentWide()).assertTrue();
      expect(store.isContentLarge()).assertFalse();
      expect(store.hasBottomTabBar()).assertTrue();
      expect(store.isSubjectDualPane()).assertTrue();
      expect(store.sheetPreferType(false)).assertEqual(SheetType.CENTER);
      expect(store.sheetPreferType(true)).assertEqual(SheetType.CENTER);

      // Foldable md below 720 (Mate XT2 double 683x744 -> single-pane detail)
      store.updateWindowSize(683, 744);
      expect(store.windowBreakpoint).assertEqual('md');
      expect(store.isSubjectDualPane()).assertFalse();

      // Wide short landscape (Pura X Max inner 940x665 -> lg width, sm height, SideRail active, short height)
      store.updateWindowSize(940, 665);
      expect(store.windowBreakpoint).assertEqual('lg');
      expect(store.heightBreakpoint).assertEqual('sm');
      expect(store.isShortHeight()).assertTrue();
      expect(store.hasBottomTabBar()).assertFalse();
      expect(store.isContentLarge()).assertTrue();
      expect(store.isSubjectDualPane()).assertTrue();
      expect(store.sheetPreferType(false)).assertEqual(SheetType.CENTER);
      expect(store.sheetPreferType(true)).assertEqual(SheetType.SIDE);

      // HdsNavigation content area narrowed by 168vp SideRail -> 772vp (contentBreakpoint = md)
      store.syncContentWidth(772);
      expect(store.contentWidthVp).assertEqual(772);
      expect(store.contentBreakpoint).assertEqual('md');
      expect(store.isContentWide()).assertTrue();
      expect(store.isContentLarge()).assertFalse();
      expect(store.sheetPreferType(true)).assertEqual(SheetType.CENTER);

      // Sub-1vp jitter is ignored by syncContentWidth epsilon guard
      store.syncContentWidth(772.4);
      expect(store.contentWidthVp).assertEqual(772);

      // Same-width window refresh (e.g. display.on('change')) preserves refined contentWidthVp
      store.updateWindowSize(940, 665);
      expect(store.contentWidthVp).assertEqual(772);
      expect(store.contentBreakpoint).assertEqual('md');

      // Folding back to outer screen resets contentWidthVp & contentBreakpoint from new windowWidthVp
      store.updateWindowSize(459, 672);
      expect(store.windowBreakpoint).assertEqual('sm');
      expect(store.contentWidthVp).assertEqual(459);
      expect(store.contentBreakpoint).assertEqual('sm');
      expect(store.hasBottomTabBar()).assertTrue();
      expect(store.isShortHeight()).assertTrue();

      // Avoid areas & cutout inset math
      store.updateAvoidAreas(40, 28, 32, 16);
      expect(store.topAvoidHeight).assertEqual(40);
      expect(store.bottomAvoidHeight).assertEqual(28);
      expect(store.leftAvoidWidth).assertEqual(32);
      expect(store.rightAvoidWidth).assertEqual(16);
      store.updateAvoidHeights(44, 24);
      expect(store.topAvoidHeight).assertEqual(44);
      expect(store.bottomAvoidHeight).assertEqual(24);
      expect(store.leftAvoidWidth).assertEqual(32);
      expect(store.rightAvoidWidth).assertEqual(16);

      expect(AppSessionStore.computeCutoutEdgeInsetPx(38, 84, 2832, false)).assertEqual(122);
      expect(AppSessionStore.computeCutoutEdgeInsetPx(2710, 84, 2832, true)).assertEqual(122);
      expect(AppSessionStore.computeCutoutEdgeInsetPx(0, 0, 2832, false)).assertEqual(0);
    });

    it('designTokensMaxWidthTabOffsetAndTransitionGuardsWork', 0, () => {
      expect(DesignTokens.CONTENT_MAX_WIDTH_READ).assertEqual(760);
      expect(DesignTokens.CONTENT_MAX_WIDTH_SETTINGS).assertEqual(860);
      expect(DesignTokens.CONTENT_MAX_WIDTH_GRID).assertEqual(1040);

      // Backward-compatible default (hasBottomTabBar = true) vs SideRail (hasBottomTabBar = false)
      expect(DesignTokens.tabContentEndOffset(24)).assertEqual(112);
      expect(DesignTokens.tabContentEndOffset(24, true)).assertEqual(112);
      expect(DesignTokens.tabContentEndOffset(24, false)).assertEqual(40);
      expect(DesignTokens.tabContentEndOffset(0, false)).assertEqual(32);

      // ImmersiveHelper sheet radius returns explicit LengthMetrics
      const sheetRadius = ImmersiveHelper.buildSheetRadius();
      expect(sheetRadius.value).assertEqual(24);

      // LongTake viewport change guard detects fold/unfold/rotation while ignoring tiny jitter
      expect(LongTakeTransitionManager.hasViewportChangedSignificantly(940, 665, 940, 665)).assertFalse();
      expect(LongTakeTransitionManager.hasViewportChangedSignificantly(940, 665, 950, 670)).assertFalse();
      expect(LongTakeTransitionManager.hasViewportChangedSignificantly(940, 665, 459, 672)).assertTrue();
      expect(LongTakeTransitionManager.hasViewportChangedSignificantly(365, 809, 809, 365)).assertTrue();
      expect(LongTakeTransitionManager.hasViewportChangedSignificantly(undefined, undefined, 459, 672)).assertFalse();
    });

    it('cacheStorageLruHashEvictionAndRefCountWork', 0, async () => {
      ResponseCacheStore.resetForTests();

      // A1 hash collision resistance for keys exceeding 96 chars with identical prefix
      const sharedPrefix: string = 'subject_detail_long_prefix_0123456789_0123456789_0123456789_0123456789_0123456789_0123456789';
      const keyA: string = ResponseCacheStore.sanitizeKey(`${sharedPrefix}_alpha`);
      const keyB: string = ResponseCacheStore.sanitizeKey(`${sharedPrefix}_beta`);
      expect(keyA !== keyB).assertTrue();
      expect(keyA.length <= 96).assertTrue();
      expect(keyB.length <= 96).assertTrue();

      // Bounded memory LRU enforces entry cap and read-your-writes before flush
      for (let i: number = 0; i < RESP_CACHE_MAX_MEMORY_ENTRIES + 15; i++) {
        ResponseCacheStore.setText(`lru_item_${i}`, `payload_${i}`);
      }
      expect(ResponseCacheStore.getMemoryEntryCount()).assertEqual(RESP_CACHE_MAX_MEMORY_ENTRIES);
      const latestVal: string = await ResponseCacheStore.getTextAsync(`lru_item_${RESP_CACHE_MAX_MEMORY_ENTRIES + 14}`);
      expect(latestVal).assertEqual(`payload_${RESP_CACHE_MAX_MEMORY_ENTRIES + 14}`);
      ResponseCacheStore.clearMemoryCache();
      expect(ResponseCacheStore.getMemoryEntryCount()).assertEqual(0);
      expect(ResponseCacheStore.getMemoryTotalChars()).assertEqual(0);

      // clearAll resets pending writes so cleared entries do not resurrect on read
      ResponseCacheStore.setText('race_key', '{"ok":true}');
      await ResponseCacheStore.clearAll();
      const afterClear: string = await ResponseCacheStore.getTextAsync('race_key');
      expect(afterClear).assertEqual('');

      // C3 eviction selector: expired first, then least-recently-accessed until count & bytes fit
      const nowMs: number = 1000000000;
      const metas: CacheMetaRecord[] = [
        new CacheMetaRecord('expired_k', 'expired_k.json', 100, nowMs - 2000, nowMs - 2000),
        new CacheMetaRecord('oldest_k', 'oldest_k.json', 400, nowMs - 100, nowMs - 500),
        new CacheMetaRecord('middle_k', 'middle_k.json', 400, nowMs - 100, nowMs - 300),
        new CacheMetaRecord('newest_k', 'newest_k.json', 400, nowMs - 100, nowMs - 100)
      ];
      const evicted: string[] = ResponseCacheStore.selectKeysToEvict(metas, nowMs, 2, 850, 1000);
      expect(evicted.length).assertEqual(2);
      expect(evicted[0]).assertEqual('expired_k');
      expect(evicted[1]).assertEqual('oldest_k');

      // Byte cap eviction even when count fits
      const byteEvicted: string[] = ResponseCacheStore.selectKeysToEvict(metas.slice(1), nowMs, 10, 800, 0);
      expect(byteEvicted.length).assertEqual(1);
      expect(byteEvicted[0]).assertEqual('oldest_k');

      // ProxyImageLoader disk filename determinism and ref-count lifecycle
      const imgUrl: string = 'https://lain.bgm.tv/pic/cover/l/12/34/5678.jpg';
      const diskName: string = ProxyImageLoader.diskFileNameForUrl(imgUrl);
      expect(diskName.endsWith('.img')).assertTrue();
      expect(ProxyImageLoader.diskFileNameForUrl(imgUrl)).assertEqual(diskName);
      expect(ProxyImageLoader.getRefCount(imgUrl)).assertEqual(0);
      ProxyImageLoader.acquire(imgUrl);
      ProxyImageLoader.acquire(imgUrl);
      expect(ProxyImageLoader.getRefCount(imgUrl)).assertEqual(2);
      ProxyImageLoader.releaseRef(imgUrl);
      expect(ProxyImageLoader.getRefCount(imgUrl)).assertEqual(1);
      ProxyImageLoader.releaseRef(imgUrl);
      expect(ProxyImageLoader.getRefCount(imgUrl)).assertEqual(0);

      ResponseCacheStore.resetForTests();
    });

    it('nonLargeImagePolicyAndDownsamplingWork', 0, () => {
      // Non-viewer URL normalization strips /l/ and /r/{n}/.../l/
      expect(HtmlParser.normalizeImageUrl('https://lain.bgm.tv/pic/cover/l/ab/cd/123.jpg'))
        .assertEqual('https://lain.bgm.tv/pic/cover/c/ab/cd/123.jpg');
      expect(HtmlParser.normalizeImageUrl('https://lain.bgm.tv/r/400/pic/cover/l/ab/cd/123.jpg'))
        .assertEqual('https://lain.bgm.tv/pic/cover/c/ab/cd/123.jpg');
      expect(HtmlParser.normalizeImageUrl('https://lain.bgm.tv/pic/crt/l/ab/cd/1.jpg'))
        .assertEqual('https://lain.bgm.tv/pic/crt/m/ab/cd/1.jpg');
      expect(HtmlParser.normalizeImageUrl('https://lain.bgm.tv/pic/user/l/000/12.jpg'))
        .assertEqual('https://lain.bgm.tv/pic/user/m/000/12.jpg');

      // Explicit allowLarge / toLargeImageUrl only for detail HD viewer
      expect(HtmlParser.normalizeImageUrl('https://lain.bgm.tv/pic/cover/l/ab/cd/123.jpg', 'https://bgm.tv', true))
        .assertEqual('https://lain.bgm.tv/pic/cover/l/ab/cd/123.jpg');
      expect(HtmlParser.toLargeImageUrl('https://lain.bgm.tv/pic/cover/c/ab/cd/123.jpg'))
        .assertEqual('https://lain.bgm.tv/pic/cover/l/ab/cd/123.jpg');
      expect(HtmlParser.toLargeImageUrl('https://lain.bgm.tv/pic/crt/m/ab/cd/1.jpg'))
        .assertEqual('https://lain.bgm.tv/pic/crt/l/ab/cd/1.jpg');

      // External non-lain URLs remain untouched
      expect(HtmlParser.normalizeImageUrl('https://example.com/pic/cover/l/demo.jpg'))
        .assertEqual('https://example.com/pic/cover/l/demo.jpg');

      // pickImageUrl never picks /l/ even in high quality mode when common/medium exist
      expect(ImmersiveHelper.pickImageUrl(
        'https://lain.bgm.tv/pic/cover/l/1.jpg',
        'https://lain.bgm.tv/pic/cover/c/1.jpg',
        'https://lain.bgm.tv/pic/cover/m/1.jpg',
        'high'
      )).assertEqual('https://lain.bgm.tv/pic/cover/c/1.jpg');
      expect(ImmersiveHelper.pickImageUrl(
        'https://lain.bgm.tv/pic/cover/l/1.jpg',
        'https://lain.bgm.tv/pic/cover/c/1.jpg',
        'https://lain.bgm.tv/pic/cover/m/1.jpg',
        'medium'
      )).assertEqual('https://lain.bgm.tv/pic/cover/m/1.jpg');

      // Downsampling preserves aspect ratio and never upscales
      const down = ProxyImageLoader.computeDesiredSize(2000, 3000, 600);
      expect(down !== null).assertTrue();
      if (down !== null) {
        expect(down.height).assertEqual(600);
        expect(down.width).assertEqual(400);
      }
      expect(ProxyImageLoader.computeDesiredSize(300, 450, 600)).assertNull();
      expect(ProxyImageLoader.computeDesiredSize(2000, 3000, 0)).assertNull();
    });

    it('imageViewerHelpersWork', 0, () => {
      // Index clamping & counter formatting
      expect(clampViewerIndex(-2, 3)).assertEqual(0);
      expect(clampViewerIndex(1, 3)).assertEqual(1);
      expect(clampViewerIndex(9, 3)).assertEqual(2);
      expect(clampViewerIndex(2, 0)).assertEqual(0);
      expect(formatViewerCounter(0, 0)).assertEqual('0/0');
      expect(formatViewerCounter(0, 1)).assertEqual('1/1');
      expect(formatViewerCounter(1, 5)).assertEqual('2/5');
      expect(formatViewerCounter(9, 3)).assertEqual('3/3');

      // Distinct original detection
      const sameItem: ImageViewerItem = {
        previewUrl: 'https://lain.bgm.tv/pic/cover/c/1.jpg',
        originalUrl: 'https://lain.bgm.tv/pic/cover/c/1.jpg'
      };
      const noOrigItem: ImageViewerItem = {
        previewUrl: 'https://lain.bgm.tv/pic/cover/c/1.jpg'
      };
      const distinctItem: ImageViewerItem = {
        previewUrl: 'https://lain.bgm.tv/pic/cover/c/1.jpg',
        originalUrl: 'https://lain.bgm.tv/pic/cover/l/1.jpg'
      };
      expect(hasDistinctOriginalUrl(undefined)).assertFalse();
      expect(hasDistinctOriginalUrl(sameItem)).assertFalse();
      expect(hasDistinctOriginalUrl(noOrigItem)).assertFalse();
      expect(hasDistinctOriginalUrl(distinctItem)).assertTrue();

      // Offset clamping & double-tap focal zoom
      expect(clampViewerOffset(120, 400, 1)).assertEqual(0);
      expect(clampViewerOffset(300, 400, 2)).assertEqual(200);
      expect(clampViewerOffset(-300, 400, 2)).assertEqual(-200);

      const centerZoom = computeDoubleTapTransform(1, 200, 400, 400, 800, 2);
      expect(centerZoom.scale).assertEqual(2);
      expect(centerZoom.offsetX).assertEqual(0);
      expect(centerZoom.offsetY).assertEqual(0);

      const leftEdgeZoom = computeDoubleTapTransform(1, 0, 400, 400, 800, 2);
      expect(leftEdgeZoom.scale).assertEqual(2);
      expect(leftEdgeZoom.offsetX).assertEqual(200);
      expect(leftEdgeZoom.offsetY).assertEqual(0);

      const rightEdgeZoom = computeDoubleTapTransform(1, 400, 800, 400, 800, 2);
      expect(rightEdgeZoom.scale).assertEqual(2);
      expect(rightEdgeZoom.offsetX).assertEqual(-200);
      expect(rightEdgeZoom.offsetY).assertEqual(-400);

      const resetZoom = computeDoubleTapTransform(2, 100, 100, 400, 800, 2);
      expect(resetZoom.scale).assertEqual(1);
      expect(resetZoom.offsetX).assertEqual(0);
      expect(resetZoom.offsetY).assertEqual(0);

      // Size label formatting
      expect(formatViewerBytesLabel(0)).assertEqual('原图');
      expect(formatViewerBytesLabel(112919)).assertEqual('原图 110 KB');
      expect(formatViewerBytesLabel(2 * 1024 * 1024)).assertEqual('原图 2.0 MB');
    });

    it('originalImageCacheEvictionAndKeysWork', 0, () => {
      const k1: string = OriginalImageCache.cacheKeyForUrl('https://lain.bgm.tv/pic/cover/l/a.jpg');
      const k2: string = OriginalImageCache.cacheKeyForUrl('https://lain.bgm.tv/pic/cover/l/b.jpg');
      expect(k1 !== k2).assertTrue();
      expect(OriginalImageCache.fileNameForKey(k1).endsWith('.orig')).assertTrue();

      const now: number = 1000 * 60 * 60 * 24 * 10; // Day 10
      const metas: OriginalImageMetaRecord[] = [
        // Expired idle (> 7d)
        new OriginalImageMetaRecord('expired', 'expired.orig', 500, 100, now - ORIG_CACHE_MAX_AGE_MS - 1000),
        // Alive, oldest access
        new OriginalImageMetaRecord('old', 'old.orig', 600, now - 5000, now - 4000),
        // Alive, middle access
        new OriginalImageMetaRecord('mid', 'mid.orig', 600, now - 3000, now - 2000),
        // Alive, newest access
        new OriginalImageMetaRecord('new', 'new.orig', 600, now - 1000, now - 500)
      ];

      // Max entries = 2, max bytes = 2000 -> evict expired + old
      const evictedByCount: OriginalImageMetaRecord[] = selectOriginalEvictionCandidates(
        metas, now, ORIG_CACHE_MAX_AGE_MS, 2, 2000
      );
      expect(evictedByCount.length).assertEqual(2);
      expect(evictedByCount[0].cacheKey).assertEqual('expired');
      expect(evictedByCount[1].cacheKey).assertEqual('old');

      // Max entries = 10, max bytes = 1000 -> evict expired + old + mid (leave only new=600)
      const evictedByBytes: OriginalImageMetaRecord[] = selectOriginalEvictionCandidates(
        metas, now, ORIG_CACHE_MAX_AGE_MS, 10, 1000
      );
      expect(evictedByBytes.length).assertEqual(3);
      expect(evictedByBytes[0].cacheKey).assertEqual('expired');
      expect(evictedByBytes[1].cacheKey).assertEqual('old');
      expect(evictedByBytes[2].cacheKey).assertEqual('mid');
    });
  });

  describe('BangumiRichContentSuite', () => {
    it('balancedDivExtractionPreventsNestedTruncation', 0, () => {
      const blogHtml: string =
        '<html><body><h1>测试日志</h1>' +
        '<div id="entry_content" class="blog_entry">' +
        '前文<div class="quote"><q>引用<div>嵌套</div></q></div>' +
        '<div class="codeHighlight"><pre>const x = 1 &lt; 2;</pre></div>' +
        '后文末尾' +
        '<div class="likes_grid"><a class="item selected" data-like-value="140" title="点赞">' +
        '<span class="emoji" style="background-image:url(\'//bgm.tv/img/smiles/tv/44.gif\')"></span>' +
        '<span class="num">5</span></a></div>' +
        '</div>' +
        '<div id="comment_list">' +
        '<div id="post_101" class="row_reply">' +
        '<div class="inner"><strong><a href="/user/a">甲</a></strong>' +
        '<small><a class="floor-anchor">#1</a> - 2027-1-1 10:00</small>' +
        '<div class="message"><img src="https://lain.bgm.tv/pic/photo/l/aa/bb/1.jpg" alt="附图"></div>' +
        '</div></div>' +
        '<div id="post_102" class="row_reply sub_reply_bg">' +
        '<div class="inner"><strong><a href="/user/b">乙</a></strong>' +
        '<small><a class="floor-anchor">#1-1</a> - 2027-1-1 10:01</small>' +
        '<div class="cmt_sub_content"><img class="smile" src="/img/smiles/tv/15.gif" alt="(bgm38)"></div>' +
        '</div></div>' +
        '<div id="post_103" class="row_reply">' +
        '<div class="inner"><strong><a href="/user/c">丙</a></strong>' +
        '<small><a class="floor-anchor">#2</a> - 2027-1-1 10:02</small>' +
        '<div class="message"><div class="quote"><q>被引用</q></div>回复内容</div>' +
        '</div></div>' +
        '</div>' +
        '<script>var data_likes_list = {"103":{"141":{"emoji":"https://bgm.tv/img/smiles/tv/101.gif","total":3,"selected":true}}};</script>' +
        '</body></html>';

      const blog: BlogDetailData = HtmlParser.parseBlogDetail(blogHtml, '999', 'https://bgm.tv');
      expect((blog.contentHtml ?? '').includes('后文末尾')).assertTrue();
      expect(blog.content.includes('前文')).assertTrue();
      expect(blog.content.includes('后文末尾')).assertTrue();
      expect((blog.reactions ?? []).length).assertEqual(1);
      expect((blog.reactions ?? [])[0].count).assertEqual(5);
      expect((blog.reactions ?? [])[0].selected).assertTrue();
      expect((blog.reactions ?? [])[0].emojiUrl).assertEqual('https://bgm.tv/img/smiles/tv/44.gif');

      // Pure-image floor #1, pure-smile sub-reply #1-1, and nested-quote floor #2 must all survive
      expect(blog.replies.length).assertEqual(3);
      expect(blog.replies[0].content.includes('图片')).assertTrue();
      expect(blog.replies[1].content).assertEqual('(bgm38)');
      expect(blog.replies[2].content.includes('回复内容')).assertTrue();
      expect((blog.replies[2].reactions ?? []).length).assertEqual(1);
      expect((blog.replies[2].reactions ?? [])[0].count).assertEqual(3);
    });

    it('richParserHandlesNonTextNodesAndSanitizesLinks', 0, () => {
      RichContentParser.clearCache();
      const html: string =
        '<p>你好<strong>世界</strong>' +
        '<img class="smile" src="/img/smiles/tv/15.gif" alt="(bgm38)">' +
        '<span class="text_mask" style="background-color:#555;color:#555">剧透<span style="color:#fff">细节</span></span>' +
        '<a href="/subject/12345">条目链接</a>' +
        '<a href="javascript:alert(1)">危险</a>' +
        '</p>' +
        '<p><a href="https://example.com"><img src="https://lain.bgm.tv/pic/photo/l/11/22/test.jpg" alt="海报"></a></p>' +
        '<div class="quote"><q>引用文本<img src="https://img.example.com/a.png" alt="外链"></q></div>' +
        '<div class="codeHighlight"><pre>if (a &lt; b) {\n  <b>raw</b>\n}</pre></div>' +
        '<ul><li>第一项</li><li>第二项</li></ul><hr>' +
        '<div class="likes_grid"><a class="item" data-like-value="1"><span class="num">2</span></a></div>';

      const doc: RichContentDoc = RichContentParser.parse(html, 'https://bgm.tv');
      expect(doc.hasNonText).assertTrue();
      // likes_grid must be stripped from body AST
      expect(doc.galleryImages.length).assertEqual(2);
      expect(doc.galleryImages[0].previewUrl).assertEqual('https://lain.bgm.tv/r/800/pic/photo/l/11/22/test.jpg');
      expect(doc.galleryImages[0].originalUrl).assertEqual('https://lain.bgm.tv/pic/photo/l/11/22/test.jpg');
      expect(doc.galleryImages[1].previewUrl).assertEqual('https://img.example.com/a.png');
      expect(doc.galleryImages[1].originalUrl).assertEqual('https://img.example.com/a.png');

      // Paragraph 0 contains text, bold, emoji, masked nodes (sharing one maskId), safe link, blocked link as plain text
      const p0 = doc.blocks[0];
      expect(p0.kind).assertEqual('paragraph');
      let foundEmoji: boolean = false;
      let foundMask: boolean = false;
      let foundSafeLink: boolean = false;
      let foundBlockedHref: boolean = false;
      let firstMaskId: number = -1;
      for (let i: number = 0; i < p0.inlines.length; i++) {
        const n = p0.inlines[i];
        if (n.kind === 'emoji') {
          foundEmoji = true;
          expect(n.imgUrl).assertEqual('https://bgm.tv/img/smiles/tv/15.gif');
        }
        if (n.masked) {
          foundMask = true;
          if (firstMaskId < 0) {
            firstMaskId = n.maskId;
          }
          expect(n.maskId).assertEqual(firstMaskId);
          expect(n.color).assertEqual('');
        }
        if (n.kind === 'link' && n.href === 'https://bgm.tv/subject/12345') {
          foundSafeLink = true;
        }
        if (n.href.toLowerCase().includes('javascript:')) {
          foundBlockedHref = true;
        }
      }
      expect(foundEmoji).assertTrue();
      expect(foundMask).assertTrue();
      expect(foundSafeLink).assertTrue();
      expect(foundBlockedHref).assertFalse();

      // Image block preserves wrapper anchor href & gallery index
      const imgBlock = doc.blocks[1];
      expect(imgBlock.kind).assertEqual('image');
      expect(imgBlock.imgIndex).assertEqual(0);
      expect(imgBlock.imgHref).assertEqual('https://example.com');

      // Quote block contains nested image with gallery index 1
      const quoteBlock = doc.blocks[2];
      expect(quoteBlock.kind).assertEqual('quote');
      expect(quoteBlock.children.length).assertEqual(2);
      expect(quoteBlock.children[1].kind).assertEqual('image');
      expect(quoteBlock.children[1].imgIndex).assertEqual(1);

      // Code block preserves newlines and raw tags as text
      const codeBlock = doc.blocks[3];
      expect(codeBlock.kind).assertEqual('code');
      expect(codeBlock.codeText.includes('if (a < b)')).assertTrue();
      expect(codeBlock.codeText.includes('\n')).assertTrue();

      // List & hr blocks
      expect(doc.blocks[4].kind).assertEqual('list');
      expect(doc.blocks[4].listItems.length).assertEqual(2);
      expect(doc.blocks[5].kind).assertEqual('hr');
    });

    it('richLinkClassifierAndColorThemeAdaptationWork', 0, () => {
      const subj: RichLinkTarget = RichContentParser.classifyLink('/subject/42', 'https://bgm.tv');
      expect(subj.kind).assertEqual('subject');
      expect(subj.id).assertEqual(42);

      const topic: RichLinkTarget = RichContentParser.classifyLink('https://bangumi.tv/group/topic/3456', 'https://bgm.tv');
      expect(topic.kind).assertEqual('topic');
      expect(topic.topicType).assertEqual('group');
      expect(topic.id).assertEqual(3456);

      const rakuen: RichLinkTarget = RichContentParser.classifyLink('https://chii.in/rakuen/topic/subject/789', 'https://bgm.tv');
      expect(rakuen.kind).assertEqual('topic');
      expect(rakuen.topicType).assertEqual('subject');
      expect(rakuen.id).assertEqual(789);

      const blog: RichLinkTarget = RichContentParser.classifyLink('/blog/101', 'https://bgm.tv');
      expect(blog.kind).assertEqual('blog');
      expect(blog.id).assertEqual(101);

      const grp: RichLinkTarget = RichContentParser.classifyLink('/group/boring', 'https://bgm.tv');
      expect(grp.kind).assertEqual('group');
      expect(grp.slug).assertEqual('boring');

      const grpAll: RichLinkTarget = RichContentParser.classifyLink('/group/all', 'https://bgm.tv');
      expect(grpAll.kind).assertEqual('external');

      const ext: RichLinkTarget = RichContentParser.classifyLink('https://example.org/page', 'https://bgm.tv');
      expect(ext.kind).assertEqual('external');

      const bad: RichLinkTarget = RichContentParser.classifyLink('javascript:void(0)', 'https://bgm.tv');
      expect(bad.kind).assertEqual('none');

      // Dark mode hides near-black inline text colors; light mode hides near-white inline text colors
      expect(RichContentParser.adaptColorForTheme('#000000', true)).assertEqual('');
      expect(RichContentParser.adaptColorForTheme('#FFFFFF', false)).assertEqual('');
      expect(RichContentParser.adaptColorForTheme('#D93025', true)).assertEqual('#D93025');
      expect(RichContentParser.adaptColorForTheme('#1A73E8', false)).assertEqual('#1A73E8');

      // Animated GIF detection ignores query string & hash
      expect(ProxyImageLoader.isAnimatedCandidateUrl('https://bgm.tv/img/smiles/tv/15.gif?v=2#top')).assertTrue();
      expect(ProxyImageLoader.isAnimatedCandidateUrl('https://lain.bgm.tv/pic/photo/l/a.jpg')).assertFalse();
      expect(ProxyImageLoader.animatedFileNameForUrl('https://bgm.tv/img/smiles/tv/15.gif').endsWith('.gif')).assertTrue();

      // Numeric Bangumi reaction emoji IDs resolve to official smile asset URLs
      expect(RichContentParser.resolveSmileIdUrl('83', 'https://bgm.tv')).assertEqual('https://bgm.tv/img/smiles/tv/60.gif');
      expect(RichContentParser.resolveSmileIdUrl(11, 'https://bgm.tv')).assertEqual('https://bgm.tv/img/smiles/bgm/11.gif');
      expect(RichContentParser.resolveSmileIdUrl(1, 'https://bgm.tv')).assertEqual('https://bgm.tv/img/smiles/bgm/01.png');
      expect(RichContentParser.resolveSmileIdUrl('200', 'https://bgm.tv')).assertEqual('https://bgm.tv/img/smiles/tv_vs/bgm_200.png');
      expect(RichContentParser.resolveSmileIdUrl('500', 'https://bgm.tv')).assertEqual('https://bgm.tv/img/smiles/tv_500/bgm_500.gif');
    });
  });

  describe('BangumiQuietStartSuite', () => {
    it('quietStartUrlAndResponseValidationWork', 0, () => {
      const checkUrl: string = buildQuietStartCheckUrl(920, 'top.myon.BangumiArk', 202000, 'stable');
      expect(checkUrl).assertEqual(
        'https://quietstart.store/api/v1/apps/920/update-check?bundle_name=top.myon.BangumiArk&version_code=202000&channel=stable'
      );

      // Up-to-date response returns null
      const latestJson: string =
        '{"ok":true,"data":{"app_id":920,"bundle_name":"top.myon.BangumiArk","current_version_code":202000,"channel":"stable","has_update":false,"update":null}}';
      expect(parseQuietStartUpdateResponse(latestJson, 920, 'top.myon.BangumiArk', 202000, 'stable')).assertNull();

      // Valid update offer
      const updateJson: string =
        '{"ok":true,"data":{"app_id":920,"bundle_name":"top.myon.BangumiArk","current_version_code":100000,"channel":"stable","has_update":true,' +
        '"update":{"version_code":202000,"version_name":"0.2.2","source_repo":"EnkanSakura/Bangumi-ark","tag":"0.2.2",' +
        '"notes":"优化缓存与富文本渲染","uri":"qingqi-installer://app/920?preview=0","intent":"v1:100000:202000:537c060ecd30e9e1e338a6ea30acd27c"}}}';
      const offer: QuietStartUpdateOffer | null = parseQuietStartUpdateResponse(
        updateJson, 920, 'top.myon.BangumiArk', 100000, 'stable'
      );
      expect(offer !== null).assertTrue();
      if (offer !== null) {
        expect(offer.version_name).assertEqual('0.2.2');
        expect(buildQuietStartReleasePageUrl(offer)).assertEqual(
          'https://github.com/EnkanSakura/Bangumi-ark/releases/tag/0.2.2'
        );
        expect(buildQuietStartDialogMessage(offer)).assertEqual('版本 0.2.2\n\n优化缓存与富文本渲染');
        const want = buildQuietStartInstallerWant(offer);
        expect(want.bundleName).assertEqual('com.tonghongxiang.hapstore');
        expect(want.abilityName).assertEqual('EntryAbility');
        expect(want.uri).assertEqual('qingqi-installer://app/920?preview=0');
        expect(want.parameters?.['quietstart.update']).assertEqual(offer.intent);
      }

      // Mismatched app_id throws
      let mismatchedThrown: boolean = false;
      try {
        parseQuietStartUpdateResponse(updateJson, 999, 'top.myon.BangumiArk', 100000, 'stable');
      } catch (e) {
        mismatchedThrown = true;
      }
      expect(mismatchedThrown).assertTrue();

      // Bad intent prefix throws
      const badIntentJson: string =
        '{"ok":true,"data":{"app_id":920,"bundle_name":"top.myon.BangumiArk","current_version_code":100000,"channel":"stable","has_update":true,' +
        '"update":{"version_code":202000,"version_name":"0.2.2","source_repo":"EnkanSakura/Bangumi-ark","tag":"0.2.2",' +
        '"notes":"","uri":"qingqi-installer://app/920?preview=0","intent":"v1:100000:202001:537c060ecd30e9e1e338a6ea30acd27c"}}}';
      let badIntentThrown: boolean = false;
      try {
        parseQuietStartUpdateResponse(badIntentJson, 920, 'top.myon.BangumiArk', 100000, 'stable');
      } catch (e) {
        badIntentThrown = true;
      }
      expect(badIntentThrown).assertTrue();

      // Invalid repo path throws in releasePage fallback
      let badRepoThrown: boolean = false;
      try {
        buildQuietStartReleasePageUrl({
          version_code: 202000,
          version_name: '0.2.2',
          notes: '',
          uri: 'qingqi-installer://app/920?preview=0',
          intent: 'v1:100000:202000:537c060ecd30e9e1e338a6ea30acd27c',
          source_repo: '../evil/repo',
          tag: '0.2.2'
        });
      } catch (e) {
        badRepoThrown = true;
      }
      expect(badRepoThrown).assertTrue();

      // Gitee repo fallback works cleanly
      expect(buildQuietStartReleasePageUrl({
        version_code: 202000,
        version_name: '0.2.2',
        notes: '',
        uri: 'qingqi-installer://app/920?preview=0',
        intent: 'v1:100000:202000:537c060ecd30e9e1e338a6ea30acd27c',
        source_repo: 'gitee.com/demo/app',
        tag: 'v0.2.2'
      })).assertEqual('https://gitee.com/demo/app/releases/tag/v0.2.2');
    });
  });
}