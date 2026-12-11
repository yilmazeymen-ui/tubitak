/**
 * Ortak UI bileşenleri, resmi logo yardımcısı ve scroll-reveal animasyonları
 */

import { routeStore } from './routeStore.js';

export const CANAKKALE_CENTER = [40.1494, 26.4036];
export const CANAKKALE_BOUNDS = [
  [39.65, 25.80],
  [40.60, 27.15],
];

export function esc(str) {
  return String(str ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

export function refreshIcons(root = document) {
  if (window.lucide && typeof window.lucide.createIcons === 'function') {
    window.lucide.createIcons({ root });
  }
}

/** Resmi Adım Adım Çanakkale logosu (açık veya koyu zemin varyantı) */
export function brandLogoImg({ dark = false, height = null } = {}) {
  const src = dark
    ? './assets/images/adim_adim_canakkale_logo_dark.png'
    : './assets/images/adim_adim_canakkale_logo.png';
  const style = height ? `style="height:${height}px;"` : '';
  return `<img class="brand-logo" src="${src}" alt="Adım Adım Çanakkale" ${style}>`;
}

/** Scroll sırasında [data-reveal] öğelerini kademeli olarak açar */
export function observeReveals(root = document) {
  const targets = root.querySelectorAll('[data-reveal]');
  if (!targets.length) return () => {};

  if (typeof IntersectionObserver === 'undefined') {
    targets.forEach((el) => el.classList.add('is-visible'));
    return () => {};
  }

  const observer = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (entry.isIntersecting) {
          entry.target.classList.add('is-visible');
          observer.unobserve(entry.target);
        }
      }
    },
    { threshold: 0.12, rootMargin: '0px 0px -40px 0px' }
  );

  targets.forEach((el) => observer.observe(el));
  return () => observer.disconnect();
}

/** Kuş uçuşu mesafe üzerinden tahmini yürüyüş süresi (80 m/dk) */
export function estimateWalkingMinutes(meters) {
  if (!Number.isFinite(meters) || meters <= 0) return '1 dk';
  const mins = Math.max(1, Math.round(meters / 80));
  if (mins < 60) return `~${mins} dk yürüyüş`;
  const h = Math.floor(mins / 60);
  const m = mins % 60;
  return m === 0 ? `~${h} sa yürüyüş` : `~${h} sa ${m} dk`;
}

export function showToast(message, action = null) {
  const region = document.getElementById('toast-region');
  if (!region) return;
  const el = document.createElement('div');
  el.className = 'toast';
  el.innerHTML = `
    <span>${esc(message)}</span>
    ${action ? `<a href="${esc(action.href)}">${esc(action.label)}</a>` : ''}
  `;
  region.appendChild(el);
  setTimeout(() => {
    el.style.opacity = '0';
    el.style.transition = 'opacity 200ms ease';
    setTimeout(() => el.remove(), 220);
  }, 3200);
}

/** Bozuk görsel bırakmayan güvenli fotoğraf etiketi (inline onerror olmadan) */
let imageFallbackInitialized = false;

export function initImageFallbackHandler() {
  if (imageFallbackInitialized || typeof document === 'undefined') return;
  imageFallbackInitialized = true;

  document.addEventListener(
    'error',
    (e) => {
      const img = e.target;
      if (!img || img.tagName !== 'IMG' || !img.hasAttribute('data-place-img')) {
        return;
      }
      const placeholder = document.createElement('div');
      const extraClass = (img.dataset.fallbackClass || '').trim();
      placeholder.className = extraClass
        ? `img-placeholder ${extraClass}`
        : 'img-placeholder';
      const label = document.createElement('span');
      label.textContent = img.dataset.fallbackAlt || '';
      placeholder.appendChild(label);
      img.replaceWith(placeholder);
    },
    true
  );
}

export function renderPlaceImage(photo, altText, extraClass = '') {
  if (!photo || !photo.url) {
    return `
      <div class="img-placeholder ${esc(extraClass)}">
        <i data-lucide="image" aria-hidden="true"></i>
        <span>${esc(altText)}</span>
      </div>
    `;
  }
  return `
    <img
      src="${esc(photo.url)}"
      alt="${esc(photo.caption || altText)}"
      loading="lazy"
      class="${esc(extraClass)}"
      data-place-img="true"
      data-fallback-alt="${esc(altText)}"
      data-fallback-class="${esc(extraClass)}"
    >
  `;
}

/** Editoryal Durak Kartı */
export function renderDestinationCard(place, { distanceLabel = '' } = {}) {
  const inRoute = routeStore.contains(place.id);
  const photo = place.photos[0] || null;
  const metaExtra = distanceLabel
    ? `<span class="meta-sep">· ${esc(distanceLabel)}</span>`
    : place.yearLabel
      ? `<span class="meta-sep">· ${esc(place.yearLabel)}</span>`
      : '';

  return `
    <article class="dest-card">
      <a class="dest-card-media" href="#/durak/${encodeURIComponent(place.id)}" aria-label="${esc(place.name)} detayını aç">
        ${renderPlaceImage(photo, place.name)}
      </a>
      <div class="dest-card-body">
        <div class="dest-card-meta">
          <span>${esc(place.categoryLabel)}</span>
          ${metaExtra}
        </div>
        <h3 class="heading-card">
          <a href="#/durak/${encodeURIComponent(place.id)}">${esc(place.name)}</a>
        </h3>
        <p class="dest-card-summary">${esc(place.summary || place.subtitle)}</p>
        ${
          place.address
            ? `<div class="dest-card-address"><i data-lucide="map-pin"></i><span>${esc(place.address)}</span></div>`
            : ''
        }
        <div class="dest-card-footer">
          <a class="text-link" href="#/durak/${encodeURIComponent(place.id)}">
            <span>Detayı İncele</span>
            <i data-lucide="arrow-right"></i>
          </a>
          <button
            type="button"
            class="btn btn-sm ${inRoute ? 'btn-route-active' : 'btn-secondary'}"
            data-toggle-route="${esc(place.id)}"
            aria-pressed="${inRoute}"
          >
            <i data-lucide="${inRoute ? 'check' : 'plus'}"></i>
            <span>${inRoute ? 'Rotada' : 'Rotaya Ekle'}</span>
          </button>
        </div>
      </div>
    </article>
  `;
}

export function renderLoadingState(message = 'Çanakkale durakları yükleniyor...', compact = false) {
  return `
    <div class="state-box ${compact ? 'state-box-compact' : ''}">
      <div class="spinner" role="status" aria-label="Yükleniyor"></div>
      <p>${esc(message)}</p>
    </div>
  `;
}

export function renderErrorState(message, compact = false) {
  return `
    <div class="state-box ${compact ? 'state-box-compact' : ''}">
      <div class="state-icon is-error"><i data-lucide="wifi-off"></i></div>
      <h3>Veriler alınamadı</h3>
      <p>${esc(message)}</p>
      <button type="button" class="btn btn-secondary" data-retry-places>
        <i data-lucide="refresh-cw"></i>
        <span>Tekrar Dene</span>
      </button>
    </div>
  `;
}

export function renderEmptyState({ title, subtitle, icon = 'compass', actionHtml = '', compact = false }) {
  return `
    <div class="state-box ${compact ? 'state-box-compact' : ''}">
      <div class="state-icon"><i data-lucide="${esc(icon)}"></i></div>
      <h3>${esc(title)}</h3>
      <p>${esc(subtitle)}</p>
      ${actionHtml}
    </div>
  `;
}

/** API anahtarı gerektirmeyen Leaflet karo katmanları */
export function createBaseTileLayer(satellite = false) {
  if (satellite) {
    return L.tileLayer(
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
      {
        maxNativeZoom: 18,
        maxZoom: 20,
        attribution: 'Tiles &copy; Esri',
      }
    );
  }
  return L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
    maxNativeZoom: 19,
    maxZoom: 20,
    attribution: '&copy; OpenStreetMap contributors',
  });
}
