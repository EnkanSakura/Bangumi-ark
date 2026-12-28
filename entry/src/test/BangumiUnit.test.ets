import { describe, it, expect } from '@ohos/hypium';
import { ApiConstants, CollectionTypeCode, SubjectTypeCode } from '../main/ets/common/Constants';
import { DesignTokens } from '../main/ets/common/DesignTokens';
import { ThemePalette } from '../main/ets/common/ThemePalette';
import { AppSettings, WebDavConfig } from '../main/ets/model/AppSettings';
import {
  AnitabiPointItem,
  BlogDetailData,
  CatalogDetailData,
  CatalogItem,
  ChannelBlogItem,
  ChannelPageData,
  EpisodeItem,
  GroupDetailData,
  GroupItem,
  RakuenTopicItem,
  RatingBucket,
  SubjectCommentItem,
  SubjectItem,
  SubjectTopicItem,
  TimelineEventItem,
  TopicDetailData,
  TopicReplyItem,
  YearbookSection
} from '../main/ets/model/BangumiModels';
import { HtmlParser } from '../main/ets/utils/HtmlParser';
import { HttpClient } from '../main/ets/utils/HttpClient';
import { ImmersiveHelper, ScrollHideDetector } from '../main/ets/utils/ImmersiveHelper';
import { ResponseCacheStore } from '../main/ets/utils/ResponseCacheStore';
import { TimeFormatHelper } from '../main/ets/utils/TimeFormatHelper';
import { CardRectSnapshot, LongTakeTransform, LongTakeTransitionManager } from '../main/ets/utils/LongTakeTransition';
import { BackupCodec, BackupPayload } from '../main/ets/utils/WebDavSyncService';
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
      const expectedDefault: string =
        'enkansakura/Bangumi-ark/0.1.0 (HarmonyOS) (https://github.com/EnkanSakura/Bangumi-ark)';
      expect(ApiConstants.APP_VERSION).assertEqual('0.1.0');
      expect(ApiConstants.USER_AGENT).assertEqual(expectedDefault);
      expect(ApiConstants.buildUserAgent('0.2.0')).assertEqual(
        'enkansakura/Bangumi-ark/0.2.0 (HarmonyOS) (https://github.com/EnkanSakura/Bangumi-ark)'
      );
      expect(ApiConstants.buildUserAgent('   ')).assertEqual(expectedDefault);
      expect(HttpClient.getAppVersion()).assertEqual('0.1.0');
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

      expect(ResponseCacheStore.sanitizeKey('tag_sub_anime/科幻:test')).assertEqual('tag_sub_anime____test');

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
  });
}