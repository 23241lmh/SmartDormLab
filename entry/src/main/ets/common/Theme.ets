// 统一视觉规范：颜色、圆角、阴影、字号，供各页面与组件复用，避免各处硬编码色值
// 本版配色整体加深、提高饱和度，字号统一上调一档，便于答辩投屏时看清
export const COLOR_BG: string = '#EEF2F9';
export const COLOR_CARD: string = '#FFFFFF';
export const COLOR_PRIMARY: string = '#123F76';
export const COLOR_PRIMARY_DEEP: string = '#0C2E58';
export const COLOR_PRIMARY_SOFT: string = '#D6E4F8';
export const COLOR_ACCENT: string = '#0E6B58';
export const COLOR_ACCENT_SOFT: string = '#CFEDE3';
export const COLOR_WARN: string = '#8A5300';
export const COLOR_WARN_SOFT: string = '#FFE7C2';
export const COLOR_DANGER: string = '#A82F22';
export const COLOR_DANGER_SOFT: string = '#FBD9D3';
export const COLOR_TEXT: string = '#101C2B';
export const COLOR_TEXT_SUB: string = '#3D5166';
export const COLOR_TEXT_MUTE: string = '#6C8098';
export const COLOR_BORDER: string = '#D9E2EE';
export const COLOR_DIVIDER: string = '#E4EAF3';

export const RADIUS_CARD: number = 16;
export const RADIUS_INNER: number = 12;
export const RADIUS_CHIP: number = 8;

export const SIZE_TITLE: number = 22;
export const SIZE_CARD_TITLE: number = 17;
export const SIZE_BODY: number = 15;
export const SIZE_HINT: number = 12;
export const SIZE_MICRO: number = 11;

export const CARD_SHADOW: ShadowOptions = {
  radius: 12,
  color: '#1A102A44',
  offsetX: 0,
  offsetY: 3
};

export const FLOAT_BUTTON_SHADOW: ShadowOptions = {
  radius: 16,
  color: '#33217A6E',
  offsetX: 0,
  offsetY: 6
};

// 设备主题色与浅色底：加深饱和度，让图标底色更醒目
export function deviceSoftColor(deviceId: string): string {
  if (deviceId === 'ac') {
    return '#CFE2FB';
  }
  if (deviceId === 'lamp') {
    return '#FFE4A8';
  }
  if (deviceId === 'curtain') {
    return '#DED3FA';
  }
  return '#C4EEE2';
}

export function deviceAccentColor(deviceId: string): string {
  if (deviceId === 'ac') {
    return '#0B4E9E';
  }
  if (deviceId === 'lamp') {
    return '#B26200';
  }
  if (deviceId === 'curtain') {
    return '#4C31A0';
  }
  return '#0A7A63';
}
