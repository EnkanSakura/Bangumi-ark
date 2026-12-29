/**
 * Spacing and sizing tokens aligned with HarmonyOS official "间隔参数" guideline:
 * https://developer.huawei.com/consumer/cn/doc/doccenter-ux-design/interval-parameter-0000002562577161.md
 * - Screen side margin: Phone 16vp (sm), Foldable 24vp (md), Tablet 32vp (lg)
 * - Screen top / bottom margin fallbacks: 36vp / 28vp
 * - Card spacing: 12vp (Padding_level6)
 * - Large control spacing (clear boundary): 16vp (Padding_level8)
 * - Normal control spacing (no clear boundary): 8vp (Padding_level4)
 * - Primary / secondary text gap: vertical 2vp (Padding_level1), horizontal 8vp (Padding_level4)
 */
export class DesignTokens {
  static readonly SPACE_XXS: number = 2;   // Padding_level1
  static readonly SPACE_XS: number = 4;    // Padding_level2
  static readonly SPACE_SM_XS: number = 6; // Padding_level3
  static readonly SPACE_SM: number = 8;    // Padding_level4
  static readonly SPACE_MD_SM: number = 10;// Padding_level5
  static readonly SPACE_MD: number = 12;   // Padding_level6 (Card spacing)
  static readonly SPACE_LG: number = 16;   // Padding_level8 (Phone side margin / large control gap)
  static readonly SPACE_XL: number = 20;   // Padding_level10
  static readonly SPACE_2XL: number = 24;  // Padding_level12 (Foldable side margin)
  static readonly SPACE_3XL: number = 32;  // Padding_level16 (Tablet side margin)

  static readonly PAGE_MARGIN_TOP: number = 36;
  static readonly PAGE_MARGIN_BOTTOM: number = 28;

  static readonly RADIUS_XS: number = 6;
  static readonly RADIUS_SM: number = 10;
  static readonly RADIUS_MD: number = 14;
  static readonly RADIUS_LG: number = 18;
  static readonly RADIUS_PILL: number = 999;

  static readonly FONT_TITLE_LG: number = 22;
  static readonly FONT_TITLE_MD: number = 17;
  static readonly FONT_TITLE_SM: number = 15;
  static readonly FONT_BODY: number = 14;
  static readonly FONT_SUB: number = 12;
  static readonly FONT_MICRO: number = 11;

  static readonly TAB_BAR_HEIGHT: number = 56;
  static readonly NAV_BAR_HEIGHT: number = 48;
  static readonly COVER_CARD_W: number = 112;
  static readonly COVER_CARD_H: number = 156;
  static readonly COVER_ROW_W: number = 78;
  static readonly COVER_ROW_H: number = 108;

  static readonly CONTENT_MAX_WIDTH_READ: number = 760;
  static readonly CONTENT_MAX_WIDTH_SETTINGS: number = 860;
  static readonly CONTENT_MAX_WIDTH_GRID: number = 1040;

  static pageMargin(breakpoint: string): number {
    if (breakpoint === 'lg') {
      return DesignTokens.SPACE_3XL;
    }
    if (breakpoint === 'md') {
      return DesignTokens.SPACE_2XL;
    }
    return DesignTokens.SPACE_LG;
  }

  static tabContentEndOffset(bottomAvoidHeight: number, hasBottomTabBar: boolean = true): number {
    if (!hasBottomTabBar) {
      return Math.max(bottomAvoidHeight, DesignTokens.SPACE_LG) + DesignTokens.SPACE_LG;
    }
    const safeBottom: number = bottomAvoidHeight > 0 ? bottomAvoidHeight : DesignTokens.PAGE_MARGIN_BOTTOM;
    return safeBottom + DesignTokens.TAB_BAR_HEIGHT + DesignTokens.SPACE_3XL;
  }

  static pageContentEndOffset(bottomAvoidHeight: number): number {
    return Math.max(DesignTokens.PAGE_MARGIN_BOTTOM, bottomAvoidHeight + DesignTokens.SPACE_SM);
  }
}
