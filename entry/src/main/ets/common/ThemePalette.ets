import { ColorMetrics, CustomColors, CustomDarkColors, CustomTheme } from '@kit.ArkUI';

export class ThemeColorPreset {
  key: string;
  name: string;
  desc: string;
  lightPrimary: string;
  lightStrong: string;
  lightSoft: string;
  lightSoftSecondary: string;
  darkPrimary: string;
  darkStrong: string;
  darkSoft: string;
  darkSoftSecondary: string;

  constructor(
    key: string,
    name: string,
    desc: string,
    lightPrimary: string,
    lightStrong: string,
    lightSoft: string,
    lightSoftSecondary: string,
    darkPrimary: string,
    darkStrong: string,
    darkSoft: string,
    darkSoftSecondary: string
  ) {
    this.key = key;
    this.name = name;
    this.desc = desc;
    this.lightPrimary = lightPrimary;
    this.lightStrong = lightStrong;
    this.lightSoft = lightSoft;
    this.lightSoftSecondary = lightSoftSecondary;
    this.darkPrimary = darkPrimary;
    this.darkStrong = darkStrong;
    this.darkSoft = darkSoft;
    this.darkSoftSecondary = darkSoftSecondary;
  }
}

interface RgbTuple {
  r: number;
  g: number;
  b: number;
}

interface HslTuple {
  h: number;
  s: number;
  l: number;
}

export interface ContrastEvaluation {
  isValid: boolean;
  normalizedHex: string;
  rawOnWhite: number;
  rawOnDark: number;
  rawWhiteOnAccent: number;
  calibratedLightOnWhite: number;
  calibratedDarkOnDark: number;
  level: string;
  summaryText: string;
}

class BangumiLightColors implements CustomColors {
  brand: ResourceColor;
  fontEmphasize: ResourceColor;
  iconEmphasize: ResourceColor;
  iconSubEmphasize: ResourceColor;
  backgroundEmphasize: ResourceColor;
  compBackgroundEmphasize: ResourceColor;
  compEmphasizeSecondary: ResourceColor;
  compEmphasizeTertiary: ResourceColor;
  interactiveFocus: ResourceColor;
  interactiveActive: ResourceColor;

  constructor(preset: ThemeColorPreset) {
    this.brand = preset.lightPrimary;
    this.fontEmphasize = preset.lightStrong;
    this.iconEmphasize = preset.lightStrong;
    this.iconSubEmphasize = preset.lightPrimary;
    this.backgroundEmphasize = preset.lightPrimary;
    this.compBackgroundEmphasize = preset.lightPrimary;
    this.compEmphasizeSecondary = preset.lightSoftSecondary;
    this.compEmphasizeTertiary = preset.lightSoft;
    this.interactiveFocus = preset.lightStrong;
    this.interactiveActive = preset.lightPrimary;
  }
}

class BangumiDarkColors implements CustomDarkColors {
  brand: ResourceColor;
  fontEmphasize: ResourceColor;
  iconEmphasize: ResourceColor;
  iconSubEmphasize: ResourceColor;
  backgroundEmphasize: ResourceColor;
  compBackgroundEmphasize: ResourceColor;
  compEmphasizeSecondary: ResourceColor;
  compEmphasizeTertiary: ResourceColor;
  interactiveFocus: ResourceColor;
  interactiveActive: ResourceColor;

  constructor(preset: ThemeColorPreset) {
    this.brand = preset.darkPrimary;
    this.fontEmphasize = preset.darkStrong;
    this.iconEmphasize = preset.darkStrong;
    this.iconSubEmphasize = preset.darkPrimary;
    this.backgroundEmphasize = preset.darkPrimary;
    this.compBackgroundEmphasize = preset.darkPrimary;
    this.compEmphasizeSecondary = preset.darkSoftSecondary;
    this.compEmphasizeTertiary = preset.darkSoft;
    this.interactiveFocus = preset.darkStrong;
    this.interactiveActive = preset.darkPrimary;
  }
}

class BangumiCustomTheme implements CustomTheme {
  colors: CustomColors;
  darkColors: CustomDarkColors;

  constructor(preset: ThemeColorPreset) {
    this.colors = new BangumiLightColors(preset);
    this.darkColors = new BangumiDarkColors(preset);
  }
}

export interface AnimeSwatchItem {
  name: string;
  hex: string;
}

export class ThemePalette {
  static readonly DEFAULT_KEY: string = 'sakura';
  static readonly CUSTOM_KEY: string = 'custom';
  static readonly DEFAULT_CUSTOM_HEX: string = '#7B5CE6';
  private static readonly LIGHT_SURFACE_HEX: string = '#FFFFFF';
  private static readonly DARK_SURFACE_HEX: string = '#1D1E20';

  static readonly ANIME_SWATCHES: AnimeSwatchItem[] = [
    { name: '樱花萌粉', hex: '#F09199' },
    { name: '初音苍绿', hex: '#39C5BB' },
    { name: '绫波冰蓝', hex: '#5EA9E6' },
    { name: '雷姆天蓝', hex: '#4A90E2' },
    { name: '紫罗兰', hex: '#7B5CE6' },
    { name: '魔法紫', hex: '#9B6BFF' },
    { name: '狂三绯红', hex: '#D63B5A' },
    { name: '凉宫星橙', hex: '#F28C28' },
    { name: '命运琥珀', hex: '#D9822B' },
    { name: '若草翠绿', hex: '#2CB67D' },
    { name: '星空靛青', hex: '#4F5BD5' },
    { name: '茶玫瑰', hex: '#C96A7D' }
  ];

  static readonly PRESETS: ThemeColorPreset[] = [
    new ThemeColorPreset(
      'sakura',
      '番组樱花粉',
      'Bangumi 经典品牌色',
      '#F09199',
      '#D65D6A',
      '#1AF09199',
      '#33F09199',
      '#F29BA3',
      '#FFABB3',
      '#2AF09199',
      '#44F09199'
    ),
    new ThemeColorPreset(
      'sky',
      '晴空天蓝',
      '清透番剧蓝调',
      '#2B8AE3',
      '#1C6FC4',
      '#1A2B8AE3',
      '#332B8AE3',
      '#58A6F5',
      '#7BBBF8',
      '#2A58A6F5',
      '#4458A6F5'
    ),
    new ThemeColorPreset(
      'harmony',
      '鸿蒙极光蓝',
      'HarmonyOS 标志品牌蓝',
      '#0A59F7',
      '#0847C9',
      '#1A0A59F7',
      '#330A59F7',
      '#317AF7',
      '#649CF9',
      '#2A317AF7',
      '#44317AF7'
    ),
    new ThemeColorPreset(
      'mint',
      '若草薄荷绿',
      '轻快日常系治愈绿',
      '#19A97E',
      '#128260',
      '#1A19A97E',
      '#3319A97E',
      '#3BC89B',
      '#66DAB4',
      '#2A3BC89B',
      '#443BC89B'
    ),
    new ThemeColorPreset(
      'violet',
      '暮光薰衣草',
      '深邃夜空紫罗兰',
      '#7B5CE6',
      '#5E3FD1',
      '#1A7B5CE6',
      '#337B5CE6',
      '#9B80F5',
      '#B6A0F9',
      '#2A9B80F5',
      '#449B80F5'
    ),
    new ThemeColorPreset(
      'amber',
      '落日琥珀橙',
      '温暖黄昏质感橙',
      '#E3791E',
      '#C25E0B',
      '#1AE3791E',
      '#33E3791E',
      '#F29849',
      '#F7B374',
      '#2AF29849',
      '#44F29849'
    ),
    new ThemeColorPreset(
      'crimson',
      '绯红石榴',
      '醒目高对比杂志红',
      '#D93F58',
      '#B52840',
      '#1AD93F58',
      '#33D93F58',
      '#F0657C',
      '#F78B9D',
      '#2AF0657C',
      '#44F0657C'
    ),
    new ThemeColorPreset(
      'teal',
      '青瓷靛蓝',
      '沉静书卷青绿色',
      '#0094A3',
      '#00727E',
      '#1A0094A3',
      '#330094A3',
      '#2EB6C4',
      '#5ACCD7',
      '#2A2EB6C4',
      '#442EB6C4'
    )
  ];

  static normalizeHex(input: string): string {
    let raw: string = input.trim().toUpperCase();
    if (raw.startsWith('#')) {
      raw = raw.substring(1);
    }
    if (raw.length === 3) {
      raw = `${raw.charAt(0)}${raw.charAt(0)}${raw.charAt(1)}${raw.charAt(1)}${raw.charAt(2)}${raw.charAt(2)}`;
    }
    if (raw.length !== 6) {
      return '';
    }
    for (let i: number = 0; i < 6; i++) {
      const ch: number = raw.charCodeAt(i);
      const isDigit: boolean = ch >= 48 && ch <= 57;
      const isHexUpper: boolean = ch >= 65 && ch <= 70;
      if (!isDigit && !isHexUpper) {
        return '';
      }
    }
    return `#${raw}`;
  }

  private static hexToRgb(hex: string): RgbTuple {
    const norm: string = ThemePalette.normalizeHex(hex);
    if (norm.length !== 7) {
      return { r: 123, g: 92, b: 230 };
    }
    const r: number = Number.parseInt(norm.substring(1, 3), 16);
    const g: number = Number.parseInt(norm.substring(3, 5), 16);
    const b: number = Number.parseInt(norm.substring(5, 7), 16);
    return { r: r, g: g, b: b };
  }

  private static channelToHex(val: number): string {
    const clamped: number = Math.max(0, Math.min(255, Math.round(val)));
    const s: string = clamped.toString(16).toUpperCase();
    return s.length === 1 ? `0${s}` : s;
  }

  private static rgbToHex(r: number, g: number, b: number): string {
    return `#${ThemePalette.channelToHex(r)}${ThemePalette.channelToHex(g)}${ThemePalette.channelToHex(b)}`;
  }

  private static rgbToHsl(rgb: RgbTuple): HslTuple {
    const r: number = rgb.r / 255;
    const g: number = rgb.g / 255;
    const b: number = rgb.b / 255;
    const maxVal: number = Math.max(r, g, b);
    const minVal: number = Math.min(r, g, b);
    const l: number = (maxVal + minVal) / 2;
    let h: number = 0;
    let s: number = 0;
    if (maxVal !== minVal) {
      const d: number = maxVal - minVal;
      s = l > 0.5 ? d / (2 - maxVal - minVal) : d / (maxVal + minVal);
      if (maxVal === r) {
        h = (g - b) / d + (g < b ? 6 : 0);
      } else if (maxVal === g) {
        h = (b - r) / d + 2;
      } else {
        h = (r - g) / d + 4;
      }
      h = h / 6;
    }
    return { h: h, s: s, l: l };
  }

  private static hueToRgb(p: number, q: number, tIn: number): number {
    let t: number = tIn;
    if (t < 0) {
      t += 1;
    }
    if (t > 1) {
      t -= 1;
    }
    if (t < 1 / 6) {
      return p + (q - p) * 6 * t;
    }
    if (t < 1 / 2) {
      return q;
    }
    if (t < 2 / 3) {
      return p + (q - p) * (2 / 3 - t) * 6;
    }
    return p;
  }

  private static hslToHex(h: number, s: number, l: number): string {
    const sc: number = Math.max(0, Math.min(1, s));
    const lc: number = Math.max(0, Math.min(1, l));
    if (sc === 0) {
      const gray: number = Math.round(lc * 255);
      return ThemePalette.rgbToHex(gray, gray, gray);
    }
    const q: number = lc < 0.5 ? lc * (1 + sc) : lc + sc - lc * sc;
    const p: number = 2 * lc - q;
    const r: number = ThemePalette.hueToRgb(p, q, h + 1 / 3) * 255;
    const g: number = ThemePalette.hueToRgb(p, q, h) * 255;
    const b: number = ThemePalette.hueToRgb(p, q, h - 1 / 3) * 255;
    return ThemePalette.rgbToHex(r, g, b);
  }

  private static linearizeChannel(channel255: number): number {
    const c: number = channel255 / 255;
    return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
  }

  static relativeLuminance(hex: string): number {
    const rgb: RgbTuple = ThemePalette.hexToRgb(hex);
    return 0.2126 * ThemePalette.linearizeChannel(rgb.r) +
      0.7152 * ThemePalette.linearizeChannel(rgb.g) +
      0.0722 * ThemePalette.linearizeChannel(rgb.b);
  }

  static contrastRatio(hexA: string, hexB: string): number {
    const lumA: number = ThemePalette.relativeLuminance(hexA);
    const lumB: number = ThemePalette.relativeLuminance(hexB);
    const lighter: number = Math.max(lumA, lumB);
    const darker: number = Math.min(lumA, lumB);
    return Math.round(((lighter + 0.05) / (darker + 0.05)) * 100) / 100;
  }

  private static withAlphaPrefix(hex: string, alphaHex: string): string {
    const norm: string = ThemePalette.normalizeHex(hex);
    if (norm.length !== 7) {
      return `#${alphaHex}7B5CE6`;
    }
    return `#${alphaHex}${norm.substring(1)}`;
  }

  static buildCustomPreset(hexInput: string): ThemeColorPreset {
    const norm: string = ThemePalette.normalizeHex(hexInput);
    const baseHex: string = norm.length === 7 ? norm : ThemePalette.DEFAULT_CUSTOM_HEX;
    const hsl: HslTuple = ThemePalette.rgbToHsl(ThemePalette.hexToRgb(baseHex));

    // Light primary keeps user hue & vibrant feel, clamping extreme lightness for white button legibility
    const lightPrimaryL: number = Math.max(0.28, Math.min(0.56, hsl.l));
    const lightPrimary: string = ThemePalette.hslToHex(hsl.h, Math.max(0.24, hsl.s), lightPrimaryL);

    // Light strong text guarantees >= 4.5:1 AA readability against #FFFFFF
    let lightStrongL: number = Math.min(0.44, lightPrimaryL - 0.06);
    let lightStrong: string = ThemePalette.hslToHex(hsl.h, Math.max(0.28, hsl.s), lightStrongL);
    while (ThemePalette.contrastRatio(lightStrong, ThemePalette.LIGHT_SURFACE_HEX) < 4.5 && lightStrongL > 0.14) {
      lightStrongL -= 0.04;
      lightStrong = ThemePalette.hslToHex(hsl.h, Math.max(0.28, hsl.s), lightStrongL);
    }

    // Dark primary & strong lift lightness so badges and links pop cleanly on #1D1E20
    let darkPrimaryL: number = Math.max(0.56, Math.min(0.72, hsl.l + 0.12));
    let darkPrimary: string = ThemePalette.hslToHex(hsl.h, Math.max(0.28, Math.min(0.88, hsl.s)), darkPrimaryL);
    while (ThemePalette.contrastRatio(darkPrimary, ThemePalette.DARK_SURFACE_HEX) < 4.5 && darkPrimaryL < 0.84) {
      darkPrimaryL += 0.04;
      darkPrimary = ThemePalette.hslToHex(hsl.h, Math.max(0.28, Math.min(0.88, hsl.s)), darkPrimaryL);
    }
    const darkStrong: string = ThemePalette.hslToHex(hsl.h, Math.max(0.28, Math.min(0.9, hsl.s)), Math.min(0.84, darkPrimaryL + 0.08));

    return new ThemeColorPreset(
      ThemePalette.CUSTOM_KEY,
      `自定义 ${baseHex}`,
      '自定义十六进制主题色',
      lightPrimary,
      lightStrong,
      ThemePalette.withAlphaPrefix(lightPrimary, '1A'),
      ThemePalette.withAlphaPrefix(lightPrimary, '33'),
      darkPrimary,
      darkStrong,
      ThemePalette.withAlphaPrefix(darkPrimary, '2A'),
      ThemePalette.withAlphaPrefix(darkPrimary, '44')
    );
  }

  static evaluateContrast(inputHex: string): ContrastEvaluation {
    const norm: string = ThemePalette.normalizeHex(inputHex);
    if (norm.length !== 7) {
      return {
        isValid: false,
        normalizedHex: '',
        rawOnWhite: 0,
        rawOnDark: 0,
        rawWhiteOnAccent: 0,
        calibratedLightOnWhite: 0,
        calibratedDarkOnDark: 0,
        level: 'INVALID',
        summaryText: '请输入有效的 6 位十六进制色值（如 #7B5CE6）'
      };
    }
    const rawOnWhite: number = ThemePalette.contrastRatio(norm, ThemePalette.LIGHT_SURFACE_HEX);
    const rawOnDark: number = ThemePalette.contrastRatio(norm, ThemePalette.DARK_SURFACE_HEX);
    const rawWhiteOnAccent: number = ThemePalette.contrastRatio('#FFFFFF', norm);
    const calibrated: ThemeColorPreset = ThemePalette.buildCustomPreset(norm);
    const calibratedLightOnWhite: number = ThemePalette.contrastRatio(calibrated.lightStrong, ThemePalette.LIGHT_SURFACE_HEX);
    const calibratedDarkOnDark: number = ThemePalette.contrastRatio(calibrated.darkStrong, ThemePalette.DARK_SURFACE_HEX);

    let level: string = 'AA';
    let summaryText: string = 'WCAG AA 对比度达标，深浅模式可读性良好';
    if (rawOnWhite >= 7.0 && rawWhiteOnAccent >= 4.5) {
      level = 'AAA';
      summaryText = 'WCAG AAA 高对比度达标，图文清晰度优秀';
    } else if (rawOnWhite < 3.0 || rawOnDark < 3.0) {
      level = 'WARN';
      summaryText = '原始色值偏亮或偏暗，已自动生成深浅模式高对比衍生色';
    }
    return {
      isValid: true,
      normalizedHex: norm,
      rawOnWhite: rawOnWhite,
      rawOnDark: rawOnDark,
      rawWhiteOnAccent: rawWhiteOnAccent,
      calibratedLightOnWhite: calibratedLightOnWhite,
      calibratedDarkOnDark: calibratedDarkOnDark,
      level: level,
      summaryText: summaryText
    };
  }

  static resolvePreset(key: string, customHex: string = ''): ThemeColorPreset {
    if (key === ThemePalette.CUSTOM_KEY) {
      return ThemePalette.buildCustomPreset(customHex);
    }
    for (let i: number = 0; i < ThemePalette.PRESETS.length; i++) {
      if (ThemePalette.PRESETS[i].key === key) {
        return ThemePalette.PRESETS[i];
      }
    }
    return ThemePalette.PRESETS[0];
  }

  static isValidKey(key: string): boolean {
    if (key === ThemePalette.CUSTOM_KEY) {
      return true;
    }
    for (let i: number = 0; i < ThemePalette.PRESETS.length; i++) {
      if (ThemePalette.PRESETS[i].key === key) {
        return true;
      }
    }
    return false;
  }

  static buildCustomTheme(key: string, customHex: string = ''): CustomTheme {
    const preset: ThemeColorPreset = ThemePalette.resolvePreset(key, customHex);
    return new BangumiCustomTheme(preset);
  }

  static primaryHex(key: string, isDark: boolean, customHex: string = ''): string {
    const preset: ThemeColorPreset = ThemePalette.resolvePreset(key, customHex);
    return isDark ? preset.darkPrimary : preset.lightPrimary;
  }

  static strongHex(key: string, isDark: boolean, customHex: string = ''): string {
    const preset: ThemeColorPreset = ThemePalette.resolvePreset(key, customHex);
    return isDark ? preset.darkStrong : preset.lightStrong;
  }

  static softHex(key: string, isDark: boolean, customHex: string = ''): string {
    const preset: ThemeColorPreset = ThemePalette.resolvePreset(key, customHex);
    return isDark ? preset.darkSoft : preset.lightSoft;
  }

  static safeColorMetrics(color: ResourceColor): ColorMetrics {
    try {
      return ColorMetrics.resourceColor(color);
    } catch (e) {
      return ColorMetrics.rgba(240, 145, 153);
    }
  }

  static primaryColorMetrics(key: string, isDark: boolean, customHex: string = ''): ColorMetrics {
    return ThemePalette.safeColorMetrics(ThemePalette.primaryHex(key, isDark, customHex));
  }
}
