import {
  GreeAcMode,
  GreeOnlineChannel,
  GreePowerState
} from '../constants/GreeConstants';

/**
 * Context-aware Liquid Glass & ambient aurora palette mapped from AC power, mode, and color scheme.
 */
export interface AcModeThemePalette {
  isOn: boolean;
  primaryColor: string;
  secondaryColor: string;
  glowTopColor: string;
  ambientMidColor: string;
  ambientBottomColor: string;
  orbPrimaryColor: string;
  orbPrimaryZero: string;
  orbSecondaryColor: string;
  orbSecondaryZero: string;
  dialHaloColor: string;
  dialHaloZero: string;
  softBgColor: string;
  glassTintColor: string;
  activeGlassTint: string;
  borderColor: string;
  badgeTextColor: string;
  sliderTrackColor: string;
  pageBgBaseColor: string;
  modeSymbol: Resource;
}

const THEME_COOL: AcModeThemePalette = {
  isOn: true,
  primaryColor: '#0A6CFF',
  secondaryColor: '#22B8FF',
  glowTopColor: '#D6EBFF',
  ambientMidColor: '#EAF4FF',
  ambientBottomColor: '#F3F7FC',
  orbPrimaryColor: '#403BA4FF',
  orbPrimaryZero: '#003BA4FF',
  orbSecondaryColor: '#3649E3FF',
  orbSecondaryZero: '#0049E3FF',
  dialHaloColor: '#1E0A6CFF',
  dialHaloZero: '#000A6CFF',
  softBgColor: '#240A6CFF',
  glassTintColor: '#A8FFFFFF',
  activeGlassTint: '#D90A6CFF',
  borderColor: '#B8FFFFFF',
  badgeTextColor: '#0A6CFF',
  sliderTrackColor: '#330A6CFF',
  pageBgBaseColor: '#EDF4FC',
  modeSymbol: $r('sys.symbol.snowflake')
};

const THEME_HEAT: AcModeThemePalette = {
  isOn: true,
  primaryColor: '#F26419',
  secondaryColor: '#FF9E3D',
  glowTopColor: '#FFE5D4',
  ambientMidColor: '#FFF2E8',
  ambientBottomColor: '#FBF7F4',
  orbPrimaryColor: '#3DFF8533',
  orbPrimaryZero: '#00FF8533',
  orbSecondaryColor: '#33FFBE66',
  orbSecondaryZero: '#00FFBE66',
  dialHaloColor: '#1EF26419',
  dialHaloZero: '#00F26419',
  softBgColor: '#24F26419',
  glassTintColor: '#A8FFFFFF',
  activeGlassTint: '#D9F26419',
  borderColor: '#B8FFFFFF',
  badgeTextColor: '#E04F16',
  sliderTrackColor: '#33F26419',
  pageBgBaseColor: '#FBF4EF',
  modeSymbol: $r('sys.symbol.flame_fill')
};

const THEME_DRY: AcModeThemePalette = {
  isOn: true,
  primaryColor: '#8B5CF6',
  secondaryColor: '#B794F4',
  glowTopColor: '#ECE4FF',
  ambientMidColor: '#F4F0FF',
  ambientBottomColor: '#F8F6FD',
  orbPrimaryColor: '#3B9F7AEA',
  orbPrimaryZero: '#009F7AEA',
  orbSecondaryColor: '#30C4B5FD',
  orbSecondaryZero: '#00C4B5FD',
  dialHaloColor: '#1C8B5CF6',
  dialHaloZero: '#008B5CF6',
  softBgColor: '#248B5CF6',
  glassTintColor: '#A8FFFFFF',
  activeGlassTint: '#D98B5CF6',
  borderColor: '#B8FFFFFF',
  badgeTextColor: '#7C3AED',
  sliderTrackColor: '#338B5CF6',
  pageBgBaseColor: '#F4F0FD',
  modeSymbol: $r('sys.symbol.drop_fill')
};

const THEME_FAN: AcModeThemePalette = {
  isOn: true,
  primaryColor: '#10B981',
  secondaryColor: '#34D399',
  glowTopColor: '#D4F7E9',
  ambientMidColor: '#EAFBF4',
  ambientBottomColor: '#F3FBF8',
  orbPrimaryColor: '#3822C997',
  orbPrimaryZero: '#0022C997',
  orbSecondaryColor: '#306EE7B7',
  orbSecondaryZero: '#006EE7B7',
  dialHaloColor: '#1C10B981',
  dialHaloZero: '#0010B981',
  softBgColor: '#2410B981',
  glassTintColor: '#A8FFFFFF',
  activeGlassTint: '#D910B981',
  borderColor: '#B8FFFFFF',
  badgeTextColor: '#059669',
  sliderTrackColor: '#3310B981',
  pageBgBaseColor: '#EEF9F4',
  modeSymbol: $r('sys.symbol.wind')
};

const THEME_AUTO: AcModeThemePalette = {
  isOn: true,
  primaryColor: '#3B82F6',
  secondaryColor: '#60A5FA',
  glowTopColor: '#DCEBFF',
  ambientMidColor: '#EDF4FF',
  ambientBottomColor: '#F5F8FD',
  orbPrimaryColor: '#384F86FF',
  orbPrimaryZero: '#004F86FF',
  orbSecondaryColor: '#307DD3FC',
  orbSecondaryZero: '#007DD3FC',
  dialHaloColor: '#1C3B82F6',
  dialHaloZero: '#003B82F6',
  softBgColor: '#243B82F6',
  glassTintColor: '#A8FFFFFF',
  activeGlassTint: '#D93B82F6',
  borderColor: '#B8FFFFFF',
  badgeTextColor: '#2563EB',
  sliderTrackColor: '#333B82F6',
  pageBgBaseColor: '#EFF5FD',
  modeSymbol: $r('sys.symbol.wand_and_stars')
};

const THEME_OFF: AcModeThemePalette = {
  isOn: false,
  primaryColor: '#6E7A8A',
  secondaryColor: '#98A4B3',
  glowTopColor: '#E3E8F0',
  ambientMidColor: '#EEF1F6',
  ambientBottomColor: '#F4F6F9',
  orbPrimaryColor: '#269BAAC0',
  orbPrimaryZero: '#009BAAC0',
  orbSecondaryColor: '#1FB4C2D6',
  orbSecondaryZero: '#00B4C2D6',
  dialHaloColor: '#006E7A8A',
  dialHaloZero: '#006E7A8A',
  softBgColor: '#1F6E7A8A',
  glassTintColor: '#A6FFFFFF',
  activeGlassTint: '#CC6E7A8A',
  borderColor: '#A8FFFFFF',
  badgeTextColor: '#5C6878',
  sliderTrackColor: '#296E7A8A',
  pageBgBaseColor: '#EEF1F6',
  modeSymbol: $r('sys.symbol.power')
};

const DARK_THEME_COOL: AcModeThemePalette = {
  isOn: true,
  primaryColor: '#3B9BFF',
  secondaryColor: '#38D2FF',
  glowTopColor: '#091A32',
  ambientMidColor: '#0C1524',
  ambientBottomColor: '#080C14',
  orbPrimaryColor: '#4A1E7CFF',
  orbPrimaryZero: '#001E7CFF',
  orbSecondaryColor: '#361CB8E8',
  orbSecondaryZero: '#001CB8E8',
  dialHaloColor: '#293B9BFF',
  dialHaloZero: '#003B9BFF',
  softBgColor: '#2E3B9BFF',
  glassTintColor: '#AD152032',
  activeGlassTint: '#D93B9BFF',
  borderColor: '#28FFFFFF',
  badgeTextColor: '#60B2FF',
  sliderTrackColor: '#403B9BFF',
  pageBgBaseColor: '#0B1320',
  modeSymbol: $r('sys.symbol.snowflake')
};

const DARK_THEME_HEAT: AcModeThemePalette = {
  isOn: true,
  primaryColor: '#FF843D',
  secondaryColor: '#FFB35C',
  glowTopColor: '#2B160B',
  ambientMidColor: '#1C1311',
  ambientBottomColor: '#0E0B0D',
  orbPrimaryColor: '#48F26819',
  orbPrimaryZero: '#00F26819',
  orbSecondaryColor: '#33FFA23D',
  orbSecondaryZero: '#00FFA23D',
  dialHaloColor: '#29FF843D',
  dialHaloZero: '#00FF843D',
  softBgColor: '#2EFF843D',
  glassTintColor: '#AD241B19',
  activeGlassTint: '#D9FF843D',
  borderColor: '#28FFFFFF',
  badgeTextColor: '#FFA166',
  sliderTrackColor: '#40FF843D',
  pageBgBaseColor: '#16100E',
  modeSymbol: $r('sys.symbol.flame_fill')
};

const DARK_THEME_DRY: AcModeThemePalette = {
  isOn: true,
  primaryColor: '#A78BFA',
  secondaryColor: '#C4B5FD',
  glowTopColor: '#1B1330',
  ambientMidColor: '#141122',
  ambientBottomColor: '#0B0A14',
  orbPrimaryColor: '#458B5CF6',
  orbPrimaryZero: '#008B5CF6',
  orbSecondaryColor: '#30B794F4',
  orbSecondaryZero: '#00B794F4',
  dialHaloColor: '#29A78BFA',
  dialHaloZero: '#00A78BFA',
  softBgColor: '#2EA78BFA',
  glassTintColor: '#AD1C182D',
  activeGlassTint: '#D9A78BFA',
  borderColor: '#28FFFFFF',
  badgeTextColor: '#C4B5FD',
  sliderTrackColor: '#40A78BFA',
  pageBgBaseColor: '#120F1F',
  modeSymbol: $r('sys.symbol.drop_fill')
};

const DARK_THEME_FAN: AcModeThemePalette = {
  isOn: true,
  primaryColor: '#34D399',
  secondaryColor: '#6EE7B7',
  glowTopColor: '#09241D',
  ambientMidColor: '#0C1A18',
  ambientBottomColor: '#080F10',
  orbPrimaryColor: '#4210B981',
  orbPrimaryZero: '#0010B981',
  orbSecondaryColor: '#3034D399',
  orbSecondaryZero: '#0034D399',
  dialHaloColor: '#2934D399',
  dialHaloZero: '#0034D399',
  softBgColor: '#2E34D399',
  glassTintColor: '#AD132321',
  activeGlassTint: '#D934D399',
  borderColor: '#28FFFFFF',
  badgeTextColor: '#6EE7B7',
  sliderTrackColor: '#4034D399',
  pageBgBaseColor: '#0B1615',
  modeSymbol: $r('sys.symbol.wind')
};

const DARK_THEME_AUTO: AcModeThemePalette = {
  isOn: true,
  primaryColor: '#5BA3FF',
  secondaryColor: '#7DD3FC',
  glowTopColor: '#0D1C34',
  ambientMidColor: '#0E1525',
  ambientBottomColor: '#090C15',
  orbPrimaryColor: '#453B82F6',
  orbPrimaryZero: '#003B82F6',
  orbSecondaryColor: '#3060A5FA',
  orbSecondaryZero: '#0060A5FA',
  dialHaloColor: '#295BA3FF',
  dialHaloZero: '#005BA3FF',
  softBgColor: '#2E5BA3FF',
  glassTintColor: '#AD162033',
  activeGlassTint: '#D95BA3FF',
  borderColor: '#28FFFFFF',
  badgeTextColor: '#7DD3FC',
  sliderTrackColor: '#405BA3FF',
  pageBgBaseColor: '#0C1322',
  modeSymbol: $r('sys.symbol.wand_and_stars')
};

const DARK_THEME_OFF: AcModeThemePalette = {
  isOn: false,
  primaryColor: '#8B9BB2',
  secondaryColor: '#A8B5C8',
  glowTopColor: '#131924',
  ambientMidColor: '#0E131D',
  ambientBottomColor: '#090C12',
  orbPrimaryColor: '#296E7F9B',
  orbPrimaryZero: '#006E7F9B',
  orbSecondaryColor: '#1F566782',
  orbSecondaryZero: '#00566782',
  dialHaloColor: '#008B9BB2',
  dialHaloZero: '#008B9BB2',
  softBgColor: '#298B9BB2',
  glassTintColor: '#AD161E2C',
  activeGlassTint: '#CC8B9BB2',
  borderColor: '#24FFFFFF',
  badgeTextColor: '#9AA8BC',
  sliderTrackColor: '#338B9BB2',
  pageBgBaseColor: '#0C111B',
  modeSymbol: $r('sys.symbol.power')
};

export function getAcModeTheme(pow: number, mod: number, isDark: boolean = false): AcModeThemePalette {
  if (pow !== GreePowerState.ON) {
    return isDark ? DARK_THEME_OFF : THEME_OFF;
  }
  switch (mod) {
    case GreeAcMode.HEAT:
      return isDark ? DARK_THEME_HEAT : THEME_HEAT;
    case GreeAcMode.DRY:
      return isDark ? DARK_THEME_DRY : THEME_DRY;
    case GreeAcMode.FAN:
      return isDark ? DARK_THEME_FAN : THEME_FAN;
    case GreeAcMode.AUTO:
      return isDark ? DARK_THEME_AUTO : THEME_AUTO;
    case GreeAcMode.COOL:
    default:
      return isDark ? DARK_THEME_COOL : THEME_COOL;
  }
}

export function getModeSymbol(mod: number): Resource {
  switch (mod) {
    case GreeAcMode.HEAT:
      return $r('sys.symbol.flame_fill');
    case GreeAcMode.DRY:
      return $r('sys.symbol.drop_fill');
    case GreeAcMode.FAN:
      return $r('sys.symbol.wind');
    case GreeAcMode.AUTO:
      return $r('sys.symbol.wand_and_stars');
    case GreeAcMode.COOL:
    default:
      return $r('sys.symbol.snowflake');
  }
}

export function formatShortChannelText(channel: GreeOnlineChannel): string {
  switch (channel) {
    case GreeOnlineChannel.LAN:
      return '本地';
    case GreeOnlineChannel.CLOUD:
      return '远程';
    case GreeOnlineChannel.OFFLINE:
    default:
      return '离线';
  }
}

export function formatControlNavChannelText(channel: GreeOnlineChannel): string {
  switch (channel) {
    case GreeOnlineChannel.LAN:
      return '本地连接';
    case GreeOnlineChannel.CLOUD:
      return '远程连接';
    case GreeOnlineChannel.OFFLINE:
    default:
      return '设备离线';
  }
}

export function getChannelDotColor(channel: GreeOnlineChannel, isDark: boolean = false): string {
  switch (channel) {
    case GreeOnlineChannel.LAN:
      return isDark ? '#34D399' : '#12B76A';
    case GreeOnlineChannel.CLOUD:
      return isDark ? '#4FA3FF' : '#0A6CFF';
    case GreeOnlineChannel.OFFLINE:
    default:
      return isDark ? '#7B8A9E' : '#98A2B3';
  }
}

export function getChannelPillBg(channel: GreeOnlineChannel, isDark: boolean = false): string {
  switch (channel) {
    case GreeOnlineChannel.LAN:
      return isDark ? '#2B34D399' : '#2412B76A';
    case GreeOnlineChannel.CLOUD:
      return isDark ? '#2E3B9BFF' : '#200A6CFF';
    case GreeOnlineChannel.OFFLINE:
    default:
      return isDark ? '#298B9BB2' : '#1F6E7A8A';
  }
}
