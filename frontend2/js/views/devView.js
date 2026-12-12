/**
 * Geliştirici Menüsü (#/dev) — Canlı Renk Paleti Düzenleyici
 */

import {
  HOME_BACKGROUNDS,
  loadDevPalette,
  PALETTE_PRESETS,
  resetDevPalette,
  saveDevPalette,
} from '../devPalette.js';
import { esc, refreshIcons, showToast } from '../ui.js';

const COLOR_FIELDS = [
  { key: 'homeBg', label: 'Ana Sayfa Koyu Zemin', varName: '--home-bg' },
  { key: 'homeBgAlt', label: 'Ana Sayfa Alt Zemin', varName: '--home-bg-alt' },
  { key: 'homeCardBg', label: 'Ana Sayfa Kart Zemini', varName: '--home-card-bg' },
  { key: 'homeAccent', label: 'Koyu Zemin Vurgu Rengi', varName: '--home-accent' },
  { key: 'brandPrimary', label: 'Ana Marka Rengi', varName: '--brand-primary' },
  { key: 'brandEmerald', label: 'İkincil / Buton Vurgusu', varName: '--brand-emerald' },
  { key: 'bgPage', label: 'İç Sayfalar Arka Planı', varName: '--bg-page' },
  { key: 'linesColor', label: 'Arka Plan Çizgi Rengi', varName: '--home-lines-stroke' },
];

export function mountDevView(container) {
  let palette = loadDevPalette();

  function render() {
    const rawOpacity = Number(palette.linesOpacity);
    const opacityPct = Math.round((Number.isFinite(rawOpacity) ? rawOpacity : 0.08) * 100);

    container.innerHTML = `
      <div class="container dev-page">
        <div class="nearby-header">
          <div>
            <span class="eyebrow">GİZLİ GELİŞTİRİCİ MENÜSÜ</span>
            <h1 class="heading-section" style="margin-top:8px;">Renk Paleti Ayarları</h1>
            <p class="section-subtitle">
              Değişiklikler anında tüm siteye uygulanır ve tarayıcınızda saklanır.
            </p>
          </div>
          <div style="display:flex;gap:10px;flex-wrap:wrap;">
            <button type="button" id="dev-copy-css" class="btn btn-secondary btn-sm">
              <i data-lucide="copy"></i>
              <span>CSS Kopyala</span>
            </button>
            <button type="button" id="dev-reset-btn" class="btn btn-secondary btn-sm">
              <i data-lucide="rotate-ccw"></i>
              <span>Varsayılana Sıfırla</span>
            </button>
            <a class="btn btn-primary btn-sm" href="#/">
              <i data-lucide="arrow-left"></i>
              <span>Ana Sayfaya Dön</span>
            </a>
          </div>
        </div>

        <!-- Arka Planlar Modu -->
        <section class="content-card" style="margin-bottom:24px;">
          <h2 style="margin-bottom:6px;">Arka Planlar</h2>
          <p style="margin:0 0 14px;font-size:0.86rem;color:var(--text-secondary);">
            Ana sayfa bölümlerinde kullanılacak arka plan dokusunu seçin.
          </p>
          <div class="dev-presets-grid">
            ${HOME_BACKGROUNDS.map(
              (bg) => `
                <button
                  type="button"
                  class="dev-preset-card ${palette.backgroundMode === bg.id ? 'is-active' : ''}"
                  data-bg-mode="${esc(bg.id)}"
                  style="${palette.backgroundMode === bg.id ? 'border-color:var(--brand-emerald);background:var(--brand-soft);' : ''}"
                >
                  <div style="display:flex;align-items:center;justify-content:space-between;width:100%;">
                    <span class="dev-preset-name">${esc(bg.name)}</span>
                    ${
                      palette.backgroundMode === bg.id
                        ? '<i data-lucide="check" style="width:16px;height:16px;color:var(--brand-emerald);"></i>'
                        : ''
                    }
                  </div>
                  <span style="font-size:0.78rem;color:var(--text-secondary);line-height:1.45;">
                    ${esc(bg.description)}
                  </span>
                </button>
              `
            ).join('')}
          </div>
        </section>

        <!-- Hazır Palet Önerileri -->
        <section class="content-card" style="margin-bottom:24px;">
          <h2 style="margin-bottom:14px;">Hazır Paletler</h2>
          <div class="dev-presets-grid">
            ${PALETTE_PRESETS.map(
              (preset, idx) => `
                <button type="button" class="dev-preset-card" data-preset="${idx}">
                  <div class="dev-swatches">
                    <span style="background:${esc(preset.values.homeBg)}"></span>
                    <span style="background:${esc(preset.values.homeCardBg)}"></span>
                    <span style="background:${esc(preset.values.homeAccent)}"></span>
                    <span style="background:${esc(preset.values.brandPrimary)}"></span>
                  </div>
                  <span class="dev-preset-name">${esc(preset.name)}</span>
                </button>
              `
            ).join('')}
          </div>
        </section>

        <!-- Canlı Renk Seçiciler -->
        <section class="content-card">
          <h2 style="margin-bottom:16px;">Özel Renkler</h2>
          <div class="dev-color-grid">
            ${COLOR_FIELDS.map(
              (f) => `
                <label class="dev-color-item">
                  <div class="dev-color-meta">
                    <span class="dev-color-label">${esc(f.label)}</span>
                    <code class="dev-color-var">${esc(f.varName)}</code>
                  </div>
                  <div class="dev-color-inputs">
                    <input
                      type="color"
                      class="dev-color-picker"
                      data-color-key="${esc(f.key)}"
                      value="${esc(palette[f.key])}"
                    >
                    <input
                      type="text"
                      class="input-field dev-hex-input"
                      data-hex-key="${esc(f.key)}"
                      value="${esc(palette[f.key])}"
                      maxlength="7"
                    >
                  </div>
                </label>
              `
            ).join('')}

            <label class="dev-color-item">
              <div class="dev-color-meta">
                <span class="dev-color-label">Çizgi Görünürlüğü</span>
                <code class="dev-color-var" id="dev-opacity-val">%${opacityPct}</code>
              </div>
              <input
                type="range"
                id="dev-lines-opacity"
                min="0"
                max="35"
                step="1"
                value="${opacityPct}"
                style="width:100%;accent-color:var(--brand-emerald);"
              >
            </label>
          </div>
        </section>

        <!-- Canlı Mini Önizleme -->
        <section class="dev-preview-box" style="margin-top:24px;">
          <div class="dev-preview-inner">
            <span class="eyebrow" style="color:var(--home-accent);">CANLI ÖNİZLEME</span>
            <h3 style="margin:8px 0 6px;font-family:var(--font-display);font-size:1.5rem;color:#F4F8F7;">
              Adım Adım Çanakkale
            </h3>
            <p style="margin:0 0 16px;font-size:0.9rem;color:rgba(230,242,238,0.75);">
              Seçtiğiniz koyu zemin, kart yüzeyi ve vurgu renkleri burada canlı olarak görünür.
            </p>
            <div class="dev-preview-card">
              <span style="color:var(--home-accent);font-size:0.75rem;font-weight:700;letter-spacing:0.1em;">ÖRNEK KART</span>
              <div style="color:#FFFFFF;font-weight:600;margin-top:4px;">Çimenlik Kalesi · Çanakkale Boğazı</div>
            </div>
          </div>
        </section>
      </div>
    `;

    refreshIcons(container);
    bindEvents();
  }

  function bindEvents() {
    container.querySelectorAll('[data-bg-mode]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const mode = btn.getAttribute('data-bg-mode');
        palette = saveDevPalette({ ...palette, backgroundMode: mode });
        render();
        const found = HOME_BACKGROUNDS.find((b) => b.id === mode);
        if (found) showToast(`Arka plan: "${found.name}" seçildi.`);
      });
    });

    container.querySelectorAll('[data-preset]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const preset = PALETTE_PRESETS[Number(btn.getAttribute('data-preset'))];
        if (!preset) return;
        palette = saveDevPalette(preset.values);
        render();
        showToast(`"${preset.name}" paleti uygulandı.`);
      });
    });

    container.querySelectorAll('[data-color-key]').forEach((picker) => {
      picker.addEventListener('input', (e) => {
        const key = picker.getAttribute('data-color-key');
        const val = e.target.value.toUpperCase();
        palette = saveDevPalette({ ...palette, [key]: val });
        const hexInput = container.querySelector(`[data-hex-key="${key}"]`);
        if (hexInput) hexInput.value = val;
      });
    });

    container.querySelectorAll('[data-hex-key]').forEach((input) => {
      input.addEventListener('change', (e) => {
        const key = input.getAttribute('data-hex-key');
        const raw = e.target.value.trim();
        if (/^#[0-9a-fA-F]{6}$/.test(raw)) {
          palette = saveDevPalette({ ...palette, [key]: raw.toUpperCase() });
          const picker = container.querySelector(`[data-color-key="${key}"]`);
          if (picker) picker.value = raw;
        }
      });
    });

    const opacitySlider = container.querySelector('#dev-lines-opacity');
    opacitySlider?.addEventListener('input', (e) => {
      const pct = Number(e.target.value);
      palette = saveDevPalette({ ...palette, linesOpacity: pct / 100 });
      const label = container.querySelector('#dev-opacity-val');
      if (label) label.textContent = `%${pct}`;
    });

    container.querySelector('#dev-reset-btn')?.addEventListener('click', () => {
      palette = resetDevPalette();
      render();
      showToast('Renk paleti varsayılana sıfırlandı.');
    });

    container.querySelector('#dev-copy-css')?.addEventListener('click', async () => {
      const cssText = `:root {\n  --home-bg: ${palette.homeBg};\n  --home-bg-alt: ${palette.homeBgAlt};\n  --home-card-bg: ${palette.homeCardBg};\n  --home-accent: ${palette.homeAccent};\n  --brand-primary: ${palette.brandPrimary};\n  --brand-emerald: ${palette.brandEmerald};\n  --bg-page: ${palette.bgPage};\n}`;
      try {
        await navigator.clipboard.writeText(cssText);
        showToast('CSS renk değişkenleri panoya kopyalandı.');
      } catch {
        showToast('Kopyalama desteklenmedi.');
      }
    });
  }

  render();
  return {
    onActivate() {},
    onDeactivate() {},
    destroy() {},
  };
}
