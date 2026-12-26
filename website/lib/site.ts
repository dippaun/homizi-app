export const BASE = (process.env.NEXT_PUBLIC_BASE_PATH || '').replace(/\/$/, '');
/** Asset URL that works under a basePath or from any folder (relative). */
export const asset = (p: string) => (BASE ? `${BASE}/${p.replace(/^\//, '')}` : `./${p.replace(/^\//, '')}`);
export const APP_URL = 'https://dippaun.github.io/homizi-app/';
export const CONTACT_EMAIL = 'hello@homizi.in';
export const C = {
  logo: '#F75620',
  orange: '#F75620',
  orangeLight: '#FF7A3D',
  orangeSoft: '#FFF3EC',
  ink: '#172033',
  inkMuted: '#5B6478',
  canvas: '#FFFFFF',
  warm: '#FFF8F2',
  surface: '#F7F3EE',
  border: 'rgba(23, 32, 51, 0.09)',
  night: '#121212',
};
