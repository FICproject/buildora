/**
 * Centralized Design Tokens for BUILDORA 60 Company Admin Portal
 *
 * Palette:
 * - Warm Off-White canvas: #F9F8F4
 * - Bright Yellow primary accent: #EFD30B
 * - Deep Charcoal sidebar & dark surfaces: #1A1A19
 */
export const ADMIN_THEME_COLORS = {
  // Primary Palette
  background: '#F9F8F4',
  accent: '#EFD30B',
  accentHover: '#DFC306',
  accentActive: '#CBB105',
  accentTint: '#FEFCE8',
  accentSoft: '#FBF5C4',
  charcoal: '#1A1A19',
  charcoalHover: '#262624',
  charcoalActive: '#30302D',
  charcoalBorder: '#2C2C2A',

  // Supporting Colors
  textPrimary: '#25251F',
  textSecondary: '#6F6E65',
  textMuted: '#8C8A7E',
  cardBackground: '#FFFFFF',
  border: '#E8E5D9',
  borderStrong: '#D5D1C2',
  mutedBackground: '#F2F0E8',

  // Semantic Colors
  success: '#16845B',
  successBg: '#ECFDF5',
  successBorder: '#BCEAD5',
  warning: '#D97706',
  warningText: '#B45309',
  warningBg: '#FFFBEB',
  warningBorder: '#FDE68A',
  error: '#DC4444',
  errorBg: '#FEF2F2',
  errorBorder: '#FECACA',
  info: '#315E9B',
  infoBg: '#EFF6FF',
  infoBorder: '#BFDBFE',
} as const;

export const ADMIN_CHART_PALETTE = [
  ADMIN_THEME_COLORS.accent,
  ADMIN_THEME_COLORS.charcoal,
  ADMIN_THEME_COLORS.info,
  ADMIN_THEME_COLORS.success,
  ADMIN_THEME_COLORS.warning,
  ADMIN_THEME_COLORS.error,
] as const;
