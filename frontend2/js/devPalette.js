/**
 * Geliştirici Renk Paleti Yöneticisi (localStorage + canlı CSS değişkenleri)
 */

const STORAGE_KEY = 'adim_adim_dev_palette_v1';

export const HOME_BACKGROUNDS = [
  {
    id: 'faceted-lines',
    name: 'Kırık Çizgiler',
    description: 'Bölümler arasında kesintisiz devam eden kırık paralel çizgi dokusu.',
  },
  {
    id: 'adventure-trails',
    name: 'Macera Haritası Yolu',
    description: 'Kıvrımlı kesikli keşif patikaları, durak halkaları ve hafif harita izleri.',
  },
  {
    id: 'none',
    name: 'Düz Zemin',
    description: 'Ek doku olmadan yalnızca arka plan rengi.',
  },
];

export const DEFAULT_PALETTE = {
  homeBg: '#000A0A',
  homeBgAlt: '#020F0E',
  homeCardBg: '#071413',
  homeAccent: '#34D399',
  brandPrimary: '#0B3D2E',
  brandEmerald: '#059669',
  bgPage: '#F6F6F2',
  linesColor: '#91C6B8',
  linesOpacity: 0.08,
  backgroundMode: 'faceted-lines',
};

export const PALETTE_PRESETS = [
  {
    name: 'Boğaz Yeşili (Varsayılan)',
    values: { ...DEFAULT_PALETTE },
  },
  {
    name: 'Derin Ege Laciverti',
    values: {
      homeBg: '#091522',
      homeBgAlt: '#0D1F33',
      homeCardBg: '#112840',
      homeAccent: '#38BDF8',
      brandPrimary: '#0F2E4D',
      brandEmerald: '#0284C7',
      bgPage: '#F4F7FA',
      linesColor: '#93C5FD',
      linesOpacity: 0.12,
    },
  },
  {
    name: 'Gece Antrasit & Kum',
    values: {
      homeBg: '#111315',
      homeBgAlt: '#171A1D',
      homeCardBg: '#1E2226',
      homeAccent: '#E2B07E',
      brandPrimary: '#1E2428',
      brandEmerald: '#C48B54',
      bgPage: '#F7F5F1',
      linesColor: '#D6C8B8',
      linesOpacity: 0.1,
    },
  },
  {
    name: 'Truva Zeytini',
    values: {
      homeBg: '#111A14',
      homeBgAlt: '#17231B',
      homeCardBg: '#1E2E23',
      homeAccent: '#86EFAC',
      brandPrimary: '#1D3B28',
      brandEmerald: '#16A34A',
      bgPage: '#F6F7F2',
      linesColor: '#A7C4B0',
      linesOpacity: 0.11,
    },
  },
];

function hexToRgba(hex, alpha) {
  const clean = String(hex || '').replace('#', '').trim();
  if (clean.length !== 6) return `rgba(145, 198, 184, ${alpha})`;
  const r = parseInt(clean.slice(0, 2), 16);
  const g = parseInt(clean.slice(2, 4), 16);
  const b = parseInt(clean.slice(4, 6), 16);
  return `rgba(${r}, ${g}, ${b}, ${alpha})`;
}

export function loadDevPalette() {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return { ...DEFAULT_PALETTE };
    const parsed = JSON.parse(raw);
    return { ...DEFAULT_PALETTE, ...parsed };
  } catch {
    return { ...DEFAULT_PALETTE };
  }
}

const STYLE_EL_ID = 'adim-dev-palette-style';

function getOrCreateStyleEl() {
  let el = document.getElementById(STYLE_EL_ID);
  if (!el) {
    el = document.createElement('style');
    el.id = STYLE_EL_ID;
    document.head.appendChild(el);
  }
  return el;
}

export function clearDevPaletteOverrides() {
  const root = document.documentElement;
  const vars = [
    '--home-bg',
    '--home-bg-alt',
    '--home-card-bg',
    '--home-accent',
    '--brand-primary',
    '--brand-emerald',
    '--accent',
    '--bg-page',
    '--home-lines-stroke',
    '--home-header-scrolled',
  ];
  for (const v of vars) {
    root.style.removeProperty(v);
  }
  const styleEl = document.getElementById(STYLE_EL_ID);
  if (styleEl) styleEl.remove();
}

export function applyDevPalette(palette) {
  const p = { ...DEFAULT_PALETTE, ...palette };
  const opacity = Number.isFinite(Number(p.linesOpacity))
    ? Math.max(0, Math.min(1, Number(p.linesOpacity)))
    : DEFAULT_PALETTE.linesOpacity;
  clearDevPaletteOverrides();

  const styleEl = getOrCreateStyleEl();
  styleEl.textContent = `
:root:not([data-theme="dark"]),
[data-theme="light"] {
  --brand-primary: ${p.brandPrimary};
  --brand-emerald: ${p.brandEmerald};
  --accent: ${p.brandEmerald};
  --bg-page: ${p.bgPage};
  --home-lines-stroke: ${hexToRgba(p.brandPrimary, opacity)};
}
[data-theme="dark"] {
  --home-bg: ${p.homeBg};
  --home-bg-alt: ${p.homeBgAlt};
  --home-card-bg: ${p.homeCardBg};
  --home-accent: ${p.homeAccent};
  --bg-page: ${p.homeBg};
  --bg-surface: ${p.homeCardBg};
  --brand-primary: ${p.brandEmerald};
  --brand-emerald: ${p.homeAccent};
  --accent: ${p.homeAccent};
  --home-lines-stroke: ${hexToRgba(p.linesColor, opacity)};
  --home-header-scrolled: ${hexToRgba(p.homeBg, 0.88)};
}
`;
}

export function saveDevPalette(palette) {
  const merged = { ...DEFAULT_PALETTE, ...palette };
  applyDevPalette(merged);
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(merged));
  } catch {}
  return merged;
}

export function resetDevPalette() {
  try {
    localStorage.removeItem(STORAGE_KEY);
  } catch {}
  clearDevPaletteOverrides();
  return { ...DEFAULT_PALETTE };
}

export function initDevPalette() {
  clearDevPaletteOverrides();
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return;
    const parsed = JSON.parse(raw);
    const isUnmodifiedOldDefault =
      (!parsed.homeBg || parsed.homeBg.toUpperCase() === '#091B1A') &&
      (!parsed.homeBgAlt || parsed.homeBgAlt.toUpperCase() === '#0C2323') &&
      (!parsed.homeCardBg || parsed.homeCardBg.toUpperCase() === '#102B2A') &&
      (!parsed.homeAccent || parsed.homeAccent.toUpperCase() === DEFAULT_PALETTE.homeAccent) &&
      (!parsed.brandPrimary || parsed.brandPrimary.toUpperCase() === DEFAULT_PALETTE.brandPrimary) &&
      (!parsed.brandEmerald || parsed.brandEmerald.toUpperCase() === DEFAULT_PALETTE.brandEmerald) &&
      (!parsed.bgPage || parsed.bgPage.toUpperCase() === DEFAULT_PALETTE.bgPage) &&
      (!parsed.linesColor || parsed.linesColor.toUpperCase() === DEFAULT_PALETTE.linesColor) &&
      (parsed.linesOpacity === undefined || Number(parsed.linesOpacity) === 0.11);
    if (isUnmodifiedOldDefault) return;
  } catch {
    return;
  }
  applyDevPalette(loadDevPalette());
}
