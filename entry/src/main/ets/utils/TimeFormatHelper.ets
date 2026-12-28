/**
 * Unified relative/absolute timestamp formatter controlled by AppSettings.timeDisplayMode.
 * Supports Bangumi relative strings ("1d 2h ago", "3h 5m ago", "2天前") and date strings
 * ("2026-12-26 18:41", "2024-2-14", "2026-10-8 23:01").
 */
export class TimeFormatHelper {
  private static pad2(n: number): string {
    return n < 10 ? `0${n}` : `${n}`;
  }

  private static formatAbsoluteDate(d: Date, includeTime: boolean): string {
    const y: number = d.getFullYear();
    const m: string = TimeFormatHelper.pad2(d.getMonth() + 1);
    const day: string = TimeFormatHelper.pad2(d.getDate());
    if (!includeTime) {
      return `${y}-${m}-${day}`;
    }
    const hh: string = TimeFormatHelper.pad2(d.getHours());
    const mm: string = TimeFormatHelper.pad2(d.getMinutes());
    return `${y}-${m}-${day} ${hh}:${mm}`;
  }

  private static parseRelativeOffsetMs(raw: string): number {
    const lower: string = raw.trim().toLowerCase();
    if (lower === 'just now' || lower === '刚刚') {
      return 0;
    }
    let totalMs: number = 0;
    let matched: boolean = false;
    const enDays: RegExpMatchArray | null = lower.match(/(\d+)\s*d(?:ay)?s?/);
    if (enDays !== null && enDays.length > 1) {
      totalMs += Number.parseInt(enDays[1], 10) * 86400000;
      matched = true;
    }
    const enHours: RegExpMatchArray | null = lower.match(/(\d+)\s*h(?:our|r)?s?/);
    if (enHours !== null && enHours.length > 1) {
      totalMs += Number.parseInt(enHours[1], 10) * 3600000;
      matched = true;
    }
    const enMins: RegExpMatchArray | null = lower.match(/(\d+)\s*m(?:in(?:ute)?)?s?/);
    if (enMins !== null && enMins.length > 1) {
      totalMs += Number.parseInt(enMins[1], 10) * 60000;
      matched = true;
    }
    const enSecs: RegExpMatchArray | null = lower.match(/(\d+)\s*s(?:ec(?:ond)?)?s?/);
    if (enSecs !== null && enSecs.length > 1) {
      totalMs += Number.parseInt(enSecs[1], 10) * 1000;
      matched = true;
    }
    if (matched && (lower.includes('ago') || /^\d+\s*[dhms]/.test(lower))) {
      return totalMs;
    }

    const cnDays: RegExpMatchArray | null = raw.match(/(\d+)\s*天前/);
    if (cnDays !== null && cnDays.length > 1) {
      return Number.parseInt(cnDays[1], 10) * 86400000;
    }
    const cnHours: RegExpMatchArray | null = raw.match(/(\d+)\s*小时前/);
    if (cnHours !== null && cnHours.length > 1) {
      return Number.parseInt(cnHours[1], 10) * 3600000;
    }
    const cnMins: RegExpMatchArray | null = raw.match(/(\d+)\s*分钟前/);
    if (cnMins !== null && cnMins.length > 1) {
      return Number.parseInt(cnMins[1], 10) * 60000;
    }
    return -1;
  }

  private static parseAbsoluteDate(raw: string): Date | null {
    const m: RegExpMatchArray | null = raw.trim().match(/^(\d{4})-(\d{1,2})-(\d{1,2})(?:\s+(\d{1,2}):(\d{2}))?/);
    if (m === null || m.length < 4) {
      return null;
    }
    const year: number = Number.parseInt(m[1], 10);
    const month: number = Number.parseInt(m[2], 10) - 1;
    const day: number = Number.parseInt(m[3], 10);
    const hasTime: boolean = m[4] !== undefined && m[5] !== undefined;
    const hour: number = hasTime ? Number.parseInt(m[4], 10) : 0;
    const min: number = hasTime ? Number.parseInt(m[5], 10) : 0;
    const d: Date = new Date(year, month, day, hour, min, 0, 0);
    if (Number.isNaN(d.getTime())) {
      return null;
    }
    return d;
  }

  private static toRelativeChinese(diffMs: number): string {
    if (diffMs < 60000) {
      return '刚刚';
    }
    const mins: number = Math.floor(diffMs / 60000);
    if (mins < 60) {
      return `${mins}分钟前`;
    }
    const hours: number = Math.floor(diffMs / 3600000);
    if (hours < 24) {
      return `${hours}小时前`;
    }
    const days: number = Math.floor(diffMs / 86400000);
    return `${days}天前`;
  }

  static formatDisplayTime(rawInput: string, mode: string, nowMs?: number): string {
    const raw: string = rawInput.trim();
    if (raw.length === 0) {
      return '';
    }
    const refNow: number = nowMs !== undefined ? nowMs : Date.now();
    const relOffsetMs: number = TimeFormatHelper.parseRelativeOffsetMs(raw);
    const absDate: Date | null = relOffsetMs < 0 ? TimeFormatHelper.parseAbsoluteDate(raw) : null;
    const hasAbsTime: boolean = /\d{1,2}:\d{2}/.test(raw);

    if (mode === 'absolute') {
      if (relOffsetMs >= 0) {
        const estimated: Date = new Date(refNow - relOffsetMs);
        return TimeFormatHelper.formatAbsoluteDate(estimated, relOffsetMs < 3 * 86400000);
      }
      if (absDate !== null) {
        return TimeFormatHelper.formatAbsoluteDate(absDate, hasAbsTime);
      }
      return raw;
    }

    // relative mode
    if (relOffsetMs >= 0) {
      return TimeFormatHelper.toRelativeChinese(relOffsetMs);
    }
    if (absDate !== null) {
      const diffMs: number = refNow - absDate.getTime();
      if (diffMs >= 0 && diffMs <= 30 * 86400000) {
        return TimeFormatHelper.toRelativeChinese(diffMs);
      }
      return TimeFormatHelper.formatAbsoluteDate(absDate, hasAbsTime);
    }
    return raw;
  }
}
