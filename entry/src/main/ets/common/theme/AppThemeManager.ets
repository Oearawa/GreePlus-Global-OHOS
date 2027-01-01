import { ConfigurationConstant } from '@kit.AbilityKit';

/**
 * Semantic light/dark surface, typography, and Liquid Glass tokens shared across all pages.
 */
export interface AppSurfacePalette {
  isDark: boolean;
  auroraTop: string;
  auroraMid: string;
  auroraBottom: string;
  auroraOrb1: string;
  auroraOrb1Zero: string;
  auroraOrb2: string;
  auroraOrb2Zero: string;
  textPrimary: string;
  textSecondary: string;
  textMuted: string;
  textDisabled: string;
  textOffTitle: string;
  cardGlassTint: string;
  cardBorder: string;
  cardBorderActive: string;
  cardShadow: string;
  heroShadow: string;
  modalGlassTint: string;
  modalBorder: string;
  modalShadow: string;
  modalBackdrop: string;
  navButtonBg: string;
  navButtonBorder: string;
  navButtonShadow: string;
  pillBg: string;
  pillSoftBg: string;
  pillBorder: string;
  dialControlBg: string;
  dialControlBorder: string;
  powerOnBg: string;
  powerOnBorder: string;
  powerOffCardBtnBg: string;
  powerOffCardBtnBorder: string;
  tileBg: string;
  tileBgGradStart: string;
  tileBgGradEnd: string;
  tileSelectedBg: string;
  tileBorder: string;
  tileSelectedBorder: string;
  tileSelectedShadow: string;
  trackBg: string;
  sliderTrackBg: string;
  sliderThumbColor: string;
  fanBarInactive: string;
  divider: string;
  inputBg: string;
  inputBorder: string;
  secondaryBtnBg: string;
  clearBtnBg: string;
  sheetBg: string;
  sheetCardBg: string;
  sheetRowBg: string;
  sheetRowSelectedBg: string;
  sheetHeaderBg: string;
  accentBlue: string;
  accentBlueSoft: string;
  dangerRed: string;
  dangerBg: string;
  dangerBorder: string;
  dangerText: string;
  warnColor: string;
  warnBg: string;
  warnBorder: string;
  warnText: string;
  successGreen: string;
  successBg: string;
  successBorder: string;
  successText: string;
  channelPillText: string;
  tagPillBg: string;
  dryHintBg: string;
  dryHintBorder: string;
}

const LIGHT_SURFACE: AppSurfacePalette = {
  isDark: false,
  auroraTop: '#D8ECFF',
  auroraMid: '#ECF4FC',
  auroraBottom: '#F4F7FC',
  auroraOrb1: '#3D4CAEFF',
  auroraOrb1Zero: '#004CAEFF',
  auroraOrb2: '#3052E2C7',
  auroraOrb2Zero: '#0052E2C7',
  textPrimary: '#142030',
  textSecondary: '#4E5B6C',
  textMuted: '#7A8698',
  textDisabled: '#B4BDC9',
  textOffTitle: '#8C97A7',
  cardGlassTint: '#B0FFFFFF',
  cardBorder: '#CCFFFFFF',
  cardBorderActive: '#D9FFFFFF',
  cardShadow: '#1010203A',
  heroShadow: '#1210203A',
  modalGlassTint: '#EBFFFFFF',
  modalBorder: '#E6FFFFFF',
  modalShadow: '#280F1E36',
  modalBackdrop: '#470E1826',
  navButtonBg: '#A6FFFFFF',
  navButtonBorder: '#E6FFFFFF',
  navButtonShadow: '#1210203A',
  pillBg: '#8CFFFFFF',
  pillSoftBg: '#7AFFFFFF',
  pillBorder: '#CCFFFFFF',
  dialControlBg: '#A6FFFFFF',
  dialControlBorder: '#E6FFFFFF',
  powerOnBg: '#B8FFFFFF',
  powerOnBorder: '#E6FFFFFF',
  powerOffCardBtnBg: '#78FFFFFF',
  powerOffCardBtnBorder: '#CCFFFFFF',
  tileBg: '#66FFFFFF',
  tileBgGradStart: '#78FFFFFF',
  tileBgGradEnd: '#54FFFFFF',
  tileSelectedBg: '#F7FFFFFF',
  tileBorder: '#99FFFFFF',
  tileSelectedBorder: '#FFFFFFFF',
  tileSelectedShadow: '#180F1E36',
  trackBg: '#16182431',
  sliderTrackBg: '#24182431',
  sliderThumbColor: '#FFFFFF',
  fanBarInactive: '#474E5B6C',
  divider: '#16142030',
  inputBg: '#12142030',
  inputBorder: '#59FFFFFF',
  secondaryBtnBg: '#14142030',
  clearBtnBg: '#1A142030',
  sheetBg: '#F1F3F5',
  sheetCardBg: '#FFFFFF',
  sheetRowBg: '#F6F8FB',
  sheetRowSelectedBg: '#EAF3FF',
  sheetHeaderBg: '#FFFFFF',
  accentBlue: '#0A6CFF',
  accentBlueSoft: '#240A6CFF',
  dangerRed: '#E84026',
  dangerBg: '#CCFFF0EE',
  dangerBorder: '#66E84026',
  dangerText: '#C42E1B',
  warnColor: '#F26419',
  warnBg: '#CCFFF3E8',
  warnBorder: '#80F26419',
  warnText: '#A8430E',
  successGreen: '#008A60',
  successBg: '#CCE8F8F0',
  successBorder: '#59008A60',
  successText: '#00734F',
  channelPillText: '#455365',
  tagPillBg: '#14142030',
  dryHintBg: '#59FFFFFF',
  dryHintBorder: '#A6FFFFFF'
};

const DARK_SURFACE: AppSurfacePalette = {
  isDark: true,
  auroraTop: '#0A1628',
  auroraMid: '#0D1422',
  auroraBottom: '#080C15',
  auroraOrb1: '#3D2272FF',
  auroraOrb1Zero: '#002272FF',
  auroraOrb2: '#2E12B89A',
  auroraOrb2Zero: '#0012B89A',
  textPrimary: '#F2F6FC',
  textSecondary: '#B0BED2',
  textMuted: '#7F90A8',
  textDisabled: '#4B596E',
  textOffTitle: '#75859C',
  cardGlassTint: '#AD151F30',
  cardBorder: '#24FFFFFF',
  cardBorderActive: '#36FFFFFF',
  cardShadow: '#52000000',
  heroShadow: '#66000000',
  modalGlassTint: '#EB172133',
  modalBorder: '#30FFFFFF',
  modalShadow: '#7A000000',
  modalBackdrop: '#8C000000',
  navButtonBg: '#B81C273B',
  navButtonBorder: '#2EFFFFFF',
  navButtonShadow: '#47000000',
  pillBg: '#A61E2B40',
  pillSoftBg: '#851A2538',
  pillBorder: '#29FFFFFF',
  dialControlBg: '#BF202E44',
  dialControlBorder: '#33FFFFFF',
  powerOnBg: '#CC223047',
  powerOnBorder: '#36FFFFFF',
  powerOffCardBtnBg: '#991E2A3D',
  powerOffCardBtnBorder: '#2BFFFFFF',
  tileBg: '#7A1D293D',
  tileBgGradStart: '#94223046',
  tileBgGradEnd: '#731A263A',
  tileSelectedBg: '#EB293B57',
  tileBorder: '#22FFFFFF',
  tileSelectedBorder: '#47FFFFFF',
  tileSelectedShadow: '#4D000000',
  trackBg: '#6B080D16',
  sliderTrackBg: '#3DFFFFFF',
  sliderThumbColor: '#F5F8FD',
  fanBarInactive: '#598DA0B8',
  divider: '#1FFFFFFF',
  inputBg: '#7A0A101B',
  inputBorder: '#26FFFFFF',
  secondaryBtnBg: '#24FFFFFF',
  clearBtnBg: '#30FFFFFF',
  sheetBg: '#0E1522',
  sheetCardBg: '#182233',
  sheetRowBg: '#182233',
  sheetRowSelectedBg: '#293B9BFF',
  sheetHeaderBg: '#131C2B',
  accentBlue: '#3B9BFF',
  accentBlueSoft: '#2E3B9BFF',
  dangerRed: '#FF634D',
  dangerBg: '#CC38171B',
  dangerBorder: '#73FF634D',
  dangerText: '#FFA396',
  warnColor: '#FF8A47',
  warnBg: '#CC382012',
  warnBorder: '#73FF8A47',
  warnText: '#FFC096',
  successGreen: '#34D399',
  successBg: '#CC123026',
  successBorder: '#6634D399',
  successText: '#7AEAC0',
  channelPillText: '#C5D3E6',
  tagPillBg: '#24FFFFFF',
  dryHintBg: '#731A2538',
  dryHintBorder: '#24FFFFFF'
};

/**
 * Reactive global appearance manager driven by HarmonyOS system ColorMode.
 */
@ObservedV2
export class AppThemeManager {
  private static instance: AppThemeManager | null = null;

  @Trace isDark: boolean = false;

  static getInstance(): AppThemeManager {
    if (AppThemeManager.instance === null) {
      AppThemeManager.instance = new AppThemeManager();
    }
    return AppThemeManager.instance;
  }

  updateFromColorMode(colorMode: ConfigurationConstant.ColorMode | undefined): void {
    this.isDark = colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
  }

  getSurface(): AppSurfacePalette {
    return this.isDark ? DARK_SURFACE : LIGHT_SURFACE;
  }
}
