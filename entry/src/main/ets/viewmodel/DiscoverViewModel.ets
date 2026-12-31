import { ChannelMeta } from '../common/Constants';
import {
  CalendarDayGroup,
  ChannelFeaturedItem,
  SubjectItem
} from '../model/BangumiModels';
import { BangumiRepository, RepoResponse } from '../model/BangumiRepository';
import { ImmersiveHelper } from '../utils/ImmersiveHelper';
import { ResponseCacheStore } from '../utils/ResponseCacheStore';
import { AppSessionStore } from './AppSessionStore';

@ObservedV2
export class ChannelFeaturedSectionVM {
  @Trace slug: string = 'anime';
  @Trace title: string = '动画';
  @Trace isLoading: boolean = false;
  @Trace errorMessage: string = '';
  @Trace items: ChannelFeaturedItem[] = [];

  constructor(slug: string) {
    this.slug = slug;
    this.title = ChannelMeta.slugToLabel(slug);
  }
}

@ObservedV2
export class DiscoverViewModel {
  @Trace isLoadingCalendar: boolean = false;
  @Trace isRefreshing: boolean = false;
  @Trace calendarError: string = '';

  @Trace calendarDays: CalendarDayGroup[] = [];
  @Trace selectedWeekdayId: number = 1;

  @Trace channelSections: ChannelFeaturedSectionVM[] = [];

  private hasInitialized: boolean = false;
  private sectionMap: Map<string, ChannelFeaturedSectionVM> = new Map<string, ChannelFeaturedSectionVM>();

  constructor() {
    const jsDay: number = new Date().getDay();
    this.selectedWeekdayId = jsDay === 0 ? 7 : jsDay;
    this.syncChannelOrder();
  }

  private getOrCreateSection(slug: string): ChannelFeaturedSectionVM {
    const existing: ChannelFeaturedSectionVM | undefined = this.sectionMap.get(slug);
    if (existing !== undefined) {
      return existing;
    }
    const created: ChannelFeaturedSectionVM = new ChannelFeaturedSectionVM(slug);
    this.sectionMap.set(slug, created);
    return created;
  }

  syncChannelOrder(): void {
    const orderedSlugs: string[] = AppSessionStore.getInstance().settings.activeOrderedChannels();
    const nextList: ChannelFeaturedSectionVM[] = [];
    for (let i: number = 0; i < orderedSlugs.length; i++) {
      nextList.push(this.getOrCreateSection(orderedSlugs[i]));
    }
    this.channelSections = nextList;
  }

  @Computed
  get currentDaySubjects(): SubjectItem[] {
    for (let i: number = 0; i < this.calendarDays.length; i++) {
      if (this.calendarDays[i].weekdayId === this.selectedWeekdayId) {
        return this.calendarDays[i].items;
      }
    }
    if (this.calendarDays.length > 0) {
      return this.calendarDays[0].items;
    }
    return [];
  }

  private hydrateCalendarDays(rawDays: CalendarDayGroup[]): CalendarDayGroup[] {
    const out: CalendarDayGroup[] = [];
    for (let i: number = 0; i < rawDays.length; i++) {
      const rd: CalendarDayGroup = rawDays[i];
      const d: CalendarDayGroup = new CalendarDayGroup();
      d.weekdayId = rd.weekdayId ?? (i + 1);
      d.cnName = rd.cnName ?? '';
      d.enName = rd.enName ?? '';
      const items: SubjectItem[] = [];
      if (Array.isArray(rd.items)) {
        for (let j: number = 0; j < rd.items.length; j++) {
          const rs: SubjectItem = rd.items[j];
          const s: SubjectItem = new SubjectItem();
          s.id = rs.id ?? 0;
          s.subjectType = rs.subjectType ?? 2;
          s.name = rs.name ?? '';
          s.nameCn = rs.nameCn ?? '';
          s.summary = rs.summary ?? '';
          s.airDate = rs.airDate ?? '';
          s.airWeekday = rs.airWeekday ?? 0;
          s.coverUrl = rs.coverUrl ?? '';
          s.coverLargeUrl = rs.coverLargeUrl ?? '';
          s.score = rs.score ?? 0;
          s.ratingTotal = rs.ratingTotal ?? 0;
          s.rank = rs.rank ?? 0;
          s.totalEpisodes = rs.totalEpisodes ?? 0;
          s.doingCount = rs.doingCount ?? 0;
          items.push(s);
        }
      }
      d.items = items;
      out.push(d);
    }
    return out;
  }

  private async hydrateFromCacheAsync(): Promise<void> {
    const cachedCal: CalendarDayGroup[] | null = await BangumiRepository.loadCachedJsonAsync<CalendarDayGroup[]>('discover_calendar');
    if (cachedCal !== null && cachedCal.length > 0 && this.calendarDays.length === 0) {
      this.calendarDays = this.hydrateCalendarDays(cachedCal);
    }
    for (let i: number = 0; i < this.channelSections.length; i++) {
      const sec: ChannelFeaturedSectionVM = this.channelSections[i];
      if (sec.items.length === 0) {
        const cachedFeat: ChannelFeaturedItem[] | null = await BangumiRepository.loadCachedJsonAsync<ChannelFeaturedItem[]>(`ch_feat_${sec.slug}`);
        if (cachedFeat !== null && cachedFeat.length > 0) {
          sec.items = cachedFeat;
        }
      }
    }
  }

  async ensureLoaded(): Promise<void> {
    if (this.hasInitialized) {
      this.syncChannelOrder();
      return;
    }
    this.hasInitialized = true;
    this.syncChannelOrder();
    await this.hydrateFromCacheAsync();
    const session: AppSessionStore = AppSessionStore.getInstance();
    const skipCal: boolean = ImmersiveHelper.shouldSkipBackgroundRefresh(
      this.calendarDays.length > 0,
      session.settings.wifiOnlySilentRefresh,
      session.settings.cacheFreshMinutes,
      await ResponseCacheStore.getEntryAgeMinutesAsync('discover_calendar')
    );
    await Promise.all([
      skipCal ? Promise.resolve() : this.loadCalendar(),
      this.loadAllChannels(false)
    ]);
  }

  async refreshAll(): Promise<void> {
    this.isRefreshing = true;
    this.syncChannelOrder();
    await Promise.all([this.loadCalendar(), this.loadAllChannels(true)]);
    this.isRefreshing = false;
  }

  async reloadEnabledChannelsIfNeeded(): Promise<void> {
    this.syncChannelOrder();
    const cookie: string = AppSessionStore.getInstance().webCookie;
    const tasks: Promise<void>[] = [];
    for (let i: number = 0; i < this.channelSections.length; i++) {
      const sec: ChannelFeaturedSectionVM = this.channelSections[i];
      if (sec.items.length === 0 && !sec.isLoading) {
        tasks.push(this.loadSingleChannel(sec, cookie));
      }
    }
    if (tasks.length > 0) {
      await Promise.all(tasks);
    }
  }

  async loadCalendar(): Promise<void> {
    if (this.calendarDays.length === 0) {
      this.isLoadingCalendar = true;
    }
    this.calendarError = '';
    const res: RepoResponse<CalendarDayGroup[]> = await BangumiRepository.fetchCalendar();
    if (res.ok) {
      this.calendarDays = res.data;
      if (res.data.length > 0) {
        BangumiRepository.saveCachedJson<CalendarDayGroup[]>('discover_calendar', res.data);
      }
    } else if (this.calendarDays.length === 0) {
      this.calendarError = res.errorMessage;
    }
    this.isLoadingCalendar = false;
  }

  async loadAllChannels(force: boolean): Promise<void> {
    const session: AppSessionStore = AppSessionStore.getInstance();
    const cookie: string = session.webCookie;
    const tasks: Promise<void>[] = [];
    for (let i: number = 0; i < this.channelSections.length; i++) {
      const sec: ChannelFeaturedSectionVM = this.channelSections[i];
      const skip: boolean = !force && ImmersiveHelper.shouldSkipBackgroundRefresh(
        sec.items.length > 0,
        session.settings.wifiOnlySilentRefresh,
        session.settings.cacheFreshMinutes,
        await ResponseCacheStore.getEntryAgeMinutesAsync(`ch_feat_${sec.slug}`)
      );
      if (!skip && (force || sec.items.length === 0)) {
        tasks.push(this.loadSingleChannel(sec, cookie));
      }
    }
    if (tasks.length > 0) {
      await Promise.all(tasks);
    }
  }

  async loadSingleChannel(sec: ChannelFeaturedSectionVM, cookie: string = ''): Promise<void> {
    if (sec.items.length === 0) {
      sec.isLoading = true;
    }
    sec.errorMessage = '';
    const res: RepoResponse<ChannelFeaturedItem[]> = await BangumiRepository.fetchChannelFeatured(sec.slug, cookie);
    if (res.ok) {
      if (res.data.length > 0) {
        sec.items = res.data;
        BangumiRepository.saveCachedJson<ChannelFeaturedItem[]>(`ch_feat_${sec.slug}`, res.data);
      } else if (sec.items.length === 0) {
        sec.errorMessage = '暂无近期注目条目';
      }
    } else if (sec.items.length === 0) {
      sec.errorMessage = res.errorMessage;
    }
    sec.isLoading = false;
  }

  selectWeekday(weekdayId: number): void {
    this.selectedWeekdayId = weekdayId;
  }
}
