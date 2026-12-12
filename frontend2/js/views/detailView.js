/**
 * 3. Durak Detay Sayfası Görünümü (Destination Detail View)
 *
 * Yalnızca backend'in sunduğu gerçek alanları gösterir (fotoğraflar, videolar,
 * tarihçe, kültürel not, sesli rehber, kaynakça, adres, koordinat ve gerçek
 * koordinatlarla hesaplanan yakındaki duraklar).
 */

import { formatShortDistance, placesRepo } from '../api.js';
import { loadDevPalette } from '../devPalette.js';
import { routeStore } from '../routeStore.js';
import {
  createBaseTileLayer,
  esc,
  refreshIcons,
  renderDestinationCard,
  renderEmptyState,
  renderErrorState,
  renderLoadingState,
  renderPlaceImage,
} from '../ui.js';

function renderDetailBackgroundSvg() {
  const mode = loadDevPalette().backgroundMode;
  if (mode === 'none') return '';

  const w = 1440;
  const h = 900;

  if (mode === 'adventure-trails') {
    const paths = [
      'M 150 0 C 120 140, 40 220, 95 360 C 150 500, 260 540, 215 690 C 180 795, 165 845, 150 900',
      'M 440 0 C 495 110, 560 190, 480 320 C 400 450, 330 530, 395 675 C 445 785, 425 840, 440 900',
      'M 740 0 C 710 150, 845 230, 825 385 C 805 540, 665 600, 705 745 C 730 830, 745 865, 740 900',
      'M 1050 0 C 1110 130, 1185 250, 1105 390 C 1025 530, 960 615, 1020 760 C 1055 835, 1045 865, 1050 900',
      'M 1310 0 C 1255 160, 1390 270, 1345 430 C 1300 590, 1220 675, 1280 800 C 1305 850, 1312 875, 1310 900',
    ];
    return `
      <div class="home-lines-layer" aria-hidden="true">
        <svg viewBox="0 0 ${w} ${h}" preserveAspectRatio="none" fill="none">
          ${paths.map((d) => `<path class="trail-dashed" d="${d}" />`).join('')}
        </svg>
      </div>
    `;
  }

  const count = 38;
  const lines = [];
  for (let i = 0; i < count; i++) {
    const t = i / (count - 1);
    const baseX = t * w;
    const centerDist = t - 0.46;
    const pinch = Math.exp(-(centerDist * centerDist) / 0.022) * -56;
    const bend = (t < 0.46 ? -1 : 1) * 28;

    const x0 = baseX.toFixed(1);
    const x1 = (baseX + bend + pinch).toFixed(1);
    const x2 = (baseX - bend * 0.7 - pinch * 0.55).toFixed(1);
    const x3 = baseX.toFixed(1);

    const y1 = (h * (0.3 + (t - 0.5) * 0.06)).toFixed(1);
    const y2 = (h * (0.7 - (t - 0.5) * 0.06)).toFixed(1);

    lines.push(`<polyline points="${x0},0 ${x1},${y1} ${x2},${y2} ${x3},${h}" />`);
  }

  return `
    <div class="home-lines-layer" aria-hidden="true">
      <svg viewBox="0 0 ${w} ${h}" preserveAspectRatio="none" fill="none">
        ${lines.join('')}
      </svg>
    </div>
  `;
}

export function mountDetailView(container, placeId) {
  let miniMap = null;
  let activePhotoIndex = 0;
  let isActive = true;
  let needsPlacesRender = false;
  let needsRouteSync = false;

  function cleanupMap() {
    if (miniMap) {
      miniMap.remove();
      miniMap = null;
    }
  }

  function render() {
    cleanupMap();

    const bgSvg = renderDetailBackgroundSvg();

    if (placesRepo.loading && placesRepo.places.length === 0) {
      container.innerHTML = `<section class="detail-page-shell">${bgSvg}<div class="container detail-page">${renderLoadingState()}</div></section>`;
      return;
    }
    if (placesRepo.error && placesRepo.places.length === 0) {
      container.innerHTML = `<section class="detail-page-shell">${bgSvg}<div class="container detail-page">${renderErrorState(placesRepo.error)}</div></section>`;
      refreshIcons(container);
      return;
    }

    const place = placesRepo.findById(placeId);
    if (!place) {
      container.innerHTML = `
        <section class="detail-page-shell">
          ${bgSvg}
          <div class="container detail-page">
            ${renderEmptyState({
              icon: 'map-pin-off',
              title: 'Durak bulunamadı',
              subtitle: 'Aradığınız turistik durak mevcut değil veya kaldırılmış olabilir.',
              actionHtml: `<a class="btn btn-primary" href="#/harita">Haritaya Dön</a>`,
            })}
          </div>
        </section>
      `;
      refreshIcons(container);
      return;
    }

    const inRoute = routeStore.contains(place.id);
    const routeOrder = routeStore.indexOf(place.id) + 1;
    const photos = place.photos;
    if (activePhotoIndex >= photos.length) activePhotoIndex = 0;
    const mainPhoto = photos[activePhotoIndex] || null;
    const nearby = placesRepo.getNearby(place, 3);

    const paragraphs = (text) =>
      String(text || '')
        .split(/\n+/)
        .map((line) => line.trim())
        .filter(Boolean)
        .map((line) => `<p>${esc(line)}</p>`)
        .join('');

    container.innerHTML = `
      <section class="detail-page-shell">
        ${bgSvg}
        <div class="container detail-page">
        <nav class="breadcrumb" aria-label="Sayfa yolu">
          <a href="#/">Ana Sayfa</a>
          <span>/</span>
          <a href="#/harita">Harita</a>
          <span>/</span>
          <span aria-current="page" style="color:var(--text-primary);font-weight:500;">${esc(place.name)}</span>
        </nav>

        <article class="detail-hero">
          <div class="detail-hero-media">
            ${renderPlaceImage(mainPhoto, place.name)}
          </div>
          ${
            mainPhoto?.caption
              ? `<div class="detail-hero-caption">${esc(mainPhoto.caption)}</div>`
              : ''
          }
          <div class="detail-hero-body">
            <div class="detail-tags">
              <span class="detail-tag">${esc(place.categoryLabel)}</span>
              ${place.eraLabel ? `<span class="detail-tag" style="background:var(--bg-page);">${esc(place.eraLabel)}</span>` : ''}
              ${place.yearLabel ? `<span class="detail-tag" style="background:var(--bg-page);">${esc(place.yearLabel)}</span>` : ''}
            </div>
            <h1 class="heading-display detail-title">${esc(place.name)}</h1>
            ${
              place.subtitle || place.summary
                ? `<p class="detail-subtitle">${esc(place.subtitle || place.summary)}</p>`
                : ''
            }
          </div>
        </article>

        <div class="detail-columns">
          <!-- Sol Sütun: Editoryal içerik -->
          <div class="detail-article">
            ${
              place.summary && place.subtitle
                ? `
                  <section class="content-card">
                    <h2>Genel Bakış</h2>
                    ${paragraphs(place.summary)}
                  </section>
                `
                : ''
            }

            ${
              place.history
                ? `
                  <section class="content-card">
                    <h2>Tarihçe</h2>
                    ${paragraphs(place.history)}
                  </section>
                `
                : ''
            }

            ${
              place.culturalNote
                ? `
                  <section class="content-card">
                    <h2>Kültürel Not</h2>
                    ${paragraphs(place.culturalNote)}
                  </section>
                `
                : ''
            }

            ${
              place.arAudioTrack?.url
                ? `
                  <section class="content-card">
                    <h2>Sesli Rehber</h2>
                    <p style="margin-bottom:12px;color:var(--text-secondary);">${esc(place.arAudioTrack.title)}</p>
                    <audio controls style="width:100%;" src="${esc(place.arAudioTrack.url)}"></audio>
                  </section>
                `
                : ''
            }

            ${
              photos.length > 1
                ? `
                  <section class="content-card">
                    <h2>Fotoğraf Galerisi</h2>
                    <div class="gallery-grid">
                      ${photos
                        .map(
                          (ph, idx) => `
                            <button
                              type="button"
                              class="gallery-item ${idx === activePhotoIndex ? 'is-active' : ''}"
                              data-select-photo="${idx}"
                            >
                              <img src="${esc(ph.url)}" alt="${esc(ph.caption || place.name)}" loading="lazy">
                              ${
                                ph.caption
                                  ? `<div class="gallery-item-cap">${esc(ph.caption)}</div>`
                                  : ''
                              }
                            </button>
                          `
                        )
                        .join('')}
                    </div>
                  </section>
                `
                : ''
            }

            ${
              place.videos.length > 0
                ? `
                  <section class="content-card">
                    <h2>Video</h2>
                    ${place.videos
                      .map(
                        (v) => `
                          <div style="margin-top:12px;">
                            ${v.title ? `<p style="font-weight:600;margin-bottom:8px;">${esc(v.title)}</p>` : ''}
                            <video controls preload="metadata" style="width:100%;border-radius:6px;background:#111;" src="${esc(v.url)}"></video>
                            ${v.caption ? `<p style="font-size:0.84rem;color:var(--text-secondary);margin-top:6px;">${esc(v.caption)}</p>` : ''}
                          </div>
                        `
                      )
                      .join('')}
                  </section>
                `
                : ''
            }

            ${
              place.sources.length > 0
                ? `
                  <section class="content-card">
                    <h2>Kaynakça</h2>
                    <ul class="sources-list">
                      ${place.sources.map((s) => `<li>${esc(s)}</li>`).join('')}
                    </ul>
                  </section>
                `
                : ''
            }
          </div>

          <!-- Sağ Sütun: Konum & Rota Aksiyonları -->
          <aside class="detail-aside">
            <div class="content-card" style="padding:20px;">
              <div class="mini-map-box">
                <div id="detail-mini-map" class="map-street-tone" aria-label="${esc(place.name)} konumu"></div>
              </div>

              <div class="meta-list">
                ${
                  place.address
                    ? `
                      <div class="meta-row">
                        <i data-lucide="map-pin"></i>
                        <div>
                          <span class="meta-label">Konum</span>
                          <span>${esc(place.address)}</span>
                        </div>
                      </div>
                    `
                    : ''
                }
                ${
                  place.cityName
                    ? `
                      <div class="meta-row">
                        <i data-lucide="compass"></i>
                        <div>
                          <span class="meta-label">Şehir</span>
                          <span>${esc(place.cityName)}</span>
                        </div>
                      </div>
                    `
                    : ''
                }
                <div class="meta-row">
                  <i data-lucide="globe"></i>
                  <div>
                    <span class="meta-label">Koordinatlar</span>
                    <span>${place.lat.toFixed(5)}° N, ${place.lng.toFixed(5)}° E</span>
                  </div>
                </div>
              </div>

              <div id="detail-route-actions" style="display:flex;flex-direction:column;gap:10px;">
                <button
                  type="button"
                  class="btn ${inRoute ? 'btn-route-active' : 'btn-accent'}"
                  data-toggle-route="${esc(place.id)}"
                >
                  <i data-lucide="${inRoute ? 'check' : 'plus'}"></i>
                  <span>${inRoute ? `Rotada (${routeOrder}. durak) — Çıkar` : 'Rotama Ekle'}</span>
                </button>
                <a class="btn btn-secondary" href="#/harita?yer=${encodeURIComponent(place.id)}">
                  <i data-lucide="map"></i>
                  <span>Haritada Göster</span>
                </a>
                ${
                  inRoute
                    ? `
                      <a class="btn btn-ghost" href="#/rota-olustur">
                        <i data-lucide="route"></i>
                        <span>Rotamı Düzenle</span>
                      </a>
                    `
                    : ''
                }
              </div>
            </div>
          </aside>
        </div>

        ${
          nearby.length > 0
            ? `
              <section class="nearby-section" aria-labelledby="nearby-heading">
                <div class="section-header">
                  <div>
                    <span class="eyebrow">YAKIN ÇEVRE</span>
                    <h2 id="nearby-heading" class="heading-section" style="margin-top:6px;">
                      Yakındaki diğer duraklar
                    </h2>
                  </div>
                </div>
                <div class="editorial-grid">
                  ${nearby
                    .map((item) =>
                      renderDestinationCard(item.place, {
                        distanceLabel: formatShortDistance(item.distanceMeters),
                      })
                    )
                    .join('')}
                </div>
              </section>
            `
            : ''
        }
        </div>
      </section>
    `;

    refreshIcons(container);
    initMiniMap(place);

    container.querySelectorAll('[data-select-photo]').forEach((btn) => {
      btn.addEventListener('click', () => {
        activePhotoIndex = Number(btn.getAttribute('data-select-photo')) || 0;
        render();
      });
    });
  }

  function initMiniMap(place) {
    const el = container.querySelector('#detail-mini-map');
    if (!el || typeof L === 'undefined') return;

    miniMap = L.map(el, {
      center: [place.lat, place.lng],
      zoom: 16,
      zoomControl: false,
      attributionControl: false,
    });
    createBaseTileLayer(false).addTo(miniMap);

    const icon = L.divIcon({
      html: `<div class="atlas-marker-pin is-selected" style="width:28px;height:28px;"></div>`,
      className: '',
      iconSize: [28, 28],
      iconAnchor: [14, 14],
    });
    L.marker([place.lat, place.lng], { icon }).addTo(miniMap);
  }

  function syncRouteControls() {
    const place = placesRepo.findById(placeId);
    if (!place) return;

    const actionsEl = container.querySelector('#detail-route-actions');
    if (actionsEl) {
      const inRoute = routeStore.contains(place.id);
      const routeOrder = routeStore.indexOf(place.id) + 1;
      actionsEl.innerHTML = `
        <button
          type="button"
          class="btn ${inRoute ? 'btn-route-active' : 'btn-accent'}"
          data-toggle-route="${esc(place.id)}"
        >
          <i data-lucide="${inRoute ? 'check' : 'plus'}"></i>
          <span>${inRoute ? `Rotada (${routeOrder}. durak) — Çıkar` : 'Rotama Ekle'}</span>
        </button>
        <a class="btn btn-secondary" href="#/harita?yer=${encodeURIComponent(place.id)}">
          <i data-lucide="map"></i>
          <span>Haritada Göster</span>
        </a>
        ${
          inRoute
            ? `
              <a class="btn btn-ghost" href="#/rota-olustur">
                <i data-lucide="route"></i>
                <span>Rotamı Düzenle</span>
              </a>
            `
            : ''
        }
      `;
      refreshIcons(actionsEl);
    }

    container.querySelectorAll('.nearby-section [data-toggle-route]').forEach((btn) => {
      const id = btn.getAttribute('data-toggle-route');
      const inRoute = routeStore.contains(id);
      btn.className = `btn btn-sm ${inRoute ? 'btn-route-active' : 'btn-secondary'}`;
      btn.setAttribute('aria-pressed', String(inRoute));
      btn.innerHTML = `
        <i data-lucide="${inRoute ? 'check' : 'plus'}"></i>
        <span>${inRoute ? 'Rotada' : 'Rotaya Ekle'}</span>
      `;
      refreshIcons(btn);
    });
  }

  render();
  const unsubPlaces = placesRepo.subscribe(() => {
    if (isActive) {
      render();
    } else {
      needsPlacesRender = true;
    }
  });
  const unsubRoute = routeStore.subscribe(() => {
    if (isActive) {
      syncRouteControls();
    } else {
      needsRouteSync = true;
    }
  });

  return {
    onActivate() {
      isActive = true;
      if (needsPlacesRender) {
        needsPlacesRender = false;
        needsRouteSync = false;
        render();
      } else {
        if (needsRouteSync) {
          needsRouteSync = false;
          syncRouteControls();
        }
        if (miniMap) {
          miniMap.invalidateSize({ animate: false });
          requestAnimationFrame(() => {
            if (isActive) miniMap?.invalidateSize({ animate: false });
          });
        }
      }
    },
    onDeactivate() {
      isActive = false;
      container.querySelectorAll('audio, video').forEach((media) => {
        try {
          media.pause();
        } catch {}
      });
    },
    destroy() {
      isActive = false;
      unsubPlaces();
      unsubRoute();
      cleanupMap();
    },
  };
}
