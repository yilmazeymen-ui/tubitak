/**
 * Çevremi Keşfet Görünümü (#/cevremi-kesfet)
 *
 * Kullanıcının canlı konumunu alarak (veya izin verilmezse tek tıkla
 * Çanakkale Merkez baz alınarak) yakındaki tüm tarihî durakları
 * en yakından en uzağa mesafe ve yürüyüş süresiyle listeler.
 */

import { formatShortDistance, haversineMeters, placesRepo } from '../api.js';
import { routeStore } from '../routeStore.js';
import {
  CANAKKALE_CENTER,
  esc,
  estimateWalkingMinutes,
  refreshIcons,
  renderEmptyState,
  renderErrorState,
  renderLoadingState,
  renderPlaceImage,
} from '../ui.js';

export function mountNearbyView(container) {
  let disposed = false;
  let isActive = true;
  let needsRender = false;
  let locationReqId = 0;

  const state = {
    locating: true,
    origin: null, // { lat, lng }
    isFallbackCenter: false,
    locationError: null,
    category: '',
  };

  function requestUserLocation() {
    if (disposed) return;
    const reqId = ++locationReqId;
    state.locating = true;
    state.locationError = null;
    state.isFallbackCenter = false;
    render();

    if (!('geolocation' in navigator)) {
      state.locating = false;
      state.locationError = 'Tarayıcınız konum servisini desteklemiyor.';
      render();
      return;
    }

    navigator.geolocation.getCurrentPosition(
      (pos) => {
        if (disposed || reqId !== locationReqId) return;
        state.locating = false;
        state.origin = {
          lat: pos.coords.latitude,
          lng: pos.coords.longitude,
        };
        state.isFallbackCenter = false;
        state.locationError = null;
        render();
      },
      (err) => {
        if (disposed || reqId !== locationReqId) return;
        state.locating = false;
        if (err.code === err.PERMISSION_DENIED) {
          state.locationError =
            'Konum izni verilmedi. Yakınınızdaki durakları görmek için tarayıcı konum iznini açabilir veya Çanakkale Merkez\'i baz alabilirsiniz.';
        } else if (err.code === err.TIMEOUT) {
          state.locationError =
            'Konum bilgisi alınırken zaman aşımı oluştu. Tekrar deneyebilir veya Çanakkale Merkez\'i baz alabilirsiniz.';
        } else {
          state.locationError =
            'Konum bilgisi şu anda belirlenemedi. Çanakkale Merkez\'i baz alarak yakındaki durakları inceleyebilirsiniz.';
        }
        render();
      },
      {
        enableHighAccuracy: true,
        timeout: 9000,
        maximumAge: 60000,
      }
    );
  }

  function useCanakkaleCenter() {
    locationReqId++;
    state.locating = false;
    state.origin = { lat: CANAKKALE_CENTER[0], lng: CANAKKALE_CENTER[1] };
    state.isFallbackCenter = true;
    state.locationError = null;
    render();
  }

  function getSortedNearby() {
    if (!state.origin) return [];
    const list = placesRepo.filter({ category: state.category });
    return list
      .map((place) => ({
        place,
        distanceMeters: haversineMeters(
          state.origin.lat,
          state.origin.lng,
          place.lat,
          place.lng
        ),
      }))
      .sort((a, b) => a.distanceMeters - b.distanceMeters);
  }

  function render() {
    if (disposed) return;
    const categories = placesRepo.getAvailableCategories();

    let bodyHtml = '';

    if (placesRepo.loading && placesRepo.places.length === 0) {
      bodyHtml = renderLoadingState('Tarihî duraklar yükleniyor...');
    } else if (placesRepo.error && placesRepo.places.length === 0) {
      bodyHtml = renderErrorState(placesRepo.error);
    } else if (state.locating) {
      bodyHtml = `
        <div class="state-box">
          <div class="spinner" role="status" aria-label="Konum belirleniyor"></div>
          <h3>Konumunuz belirleniyor...</h3>
          <p>Bulunduğunuz noktaya en yakın tarihî duraklar hesaplanıyor.</p>
          <button type="button" class="btn btn-secondary btn-sm" id="use-center-btn">
            <i data-lucide="map-pin"></i>
            <span>Çanakkale Merkez'i Baz Al</span>
          </button>
        </div>
      `;
    } else if (state.locationError && !state.origin) {
      bodyHtml = `
        <div class="state-box">
          <div class="state-icon is-error"><i data-lucide="map-pin-off"></i></div>
          <h3>Konum alınamadı</h3>
          <p>${esc(state.locationError)}</p>
          <div style="display:flex;gap:10px;justify-content:center;flex-wrap:wrap;">
            <button type="button" class="btn btn-primary" id="use-center-btn">
              <i data-lucide="compass"></i>
              <span>Çanakkale Merkez'i Baz Al</span>
            </button>
            <button type="button" class="btn btn-secondary" id="retry-location-btn">
              <i data-lucide="refresh-cw"></i>
              <span>Konumu Tekrar Dene</span>
            </button>
          </div>
        </div>
      `;
    } else {
      const sorted = getSortedNearby();

      const statusBar = `
        <div class="nearby-status-bar">
          <div class="nearby-status-info">
            <span class="status-dot ${state.isFallbackCenter ? 'is-fallback' : ''}" aria-hidden="true"></span>
            <span>
              ${
                state.isFallbackCenter
                  ? '<strong>Çanakkale Merkez</strong> baz alınarak en yakın duraklar sıralandı.'
                  : '<strong>Canlı konumunuza</strong> göre en yakın duraklar sıralandı.'
              }
            </span>
          </div>
          <div style="display:flex;gap:8px;flex-wrap:wrap;">
            <button type="button" class="btn btn-secondary btn-sm" id="retry-location-btn">
              <i data-lucide="locate-fixed"></i>
              <span>Konumu Yenile</span>
            </button>
            ${
              !state.isFallbackCenter
                ? `
                  <button type="button" class="btn btn-ghost btn-sm" id="use-center-btn">
                    <span>Merkezi Baz Al</span>
                  </button>
                `
                : ''
            }
          </div>
        </div>
      `;

      const filterBar =
        categories.length > 0
          ? `
            <div class="nearby-filters" role="group" aria-label="Kategori filtresi">
              <button type="button" class="chip ${!state.category ? 'is-active' : ''}" data-nearby-cat="">
                Tümü (${placesRepo.places.length})
              </button>
              ${categories
                .map(
                  (c) => `
                    <button
                      type="button"
                      class="chip ${state.category === c.key ? 'is-active' : ''}"
                      data-nearby-cat="${esc(c.key)}"
                    >
                      ${esc(c.label)}
                    </button>
                  `
                )
                .join('')}
            </div>
          `
          : '';

      const listHtml =
        sorted.length === 0
          ? renderEmptyState({
              title: 'Bu kategoride durak bulunamadı',
              subtitle: 'Farklı bir kategori seçerek tüm yakındaki durakları görebilirsiniz.',
              actionHtml: `<button type="button" class="btn btn-secondary btn-sm" data-nearby-cat="">Tümünü Göster</button>`,
            })
          : `
            <div class="nearby-list">
              ${sorted
                .map((item, idx) => {
                  const p = item.place;
                  const photo = p.photos[0] || null;
                  const inRoute = routeStore.contains(p.id);
                  const distLabel = formatShortDistance(item.distanceMeters);
                  const walkLabel = estimateWalkingMinutes(item.distanceMeters);
                  const rank = String(idx + 1).padStart(2, '0');

                  return `
                    <article class="nearby-row">
                      <span class="nearby-rank">${rank}</span>
                      <a class="nearby-thumb" href="#/durak/${encodeURIComponent(p.id)}">
                        ${renderPlaceImage(photo, p.name)}
                      </a>
                      <div class="nearby-info">
                        <div class="nearby-meta-top">
                          <span class="distance-pill">
                            <i data-lucide="navigation" style="width:12px;height:12px;"></i>
                            <span>${esc(distLabel)}</span>
                          </span>
                          <span class="walk-pill">
                            <i data-lucide="footprints" style="width:13px;height:13px;"></i>
                            <span>${esc(walkLabel)}</span>
                          </span>
                          <span class="map-place-cat" style="margin-left:2px;">${esc(p.categoryLabel)}</span>
                        </div>
                        <h2 class="heading-card" style="font-size:1.12rem;">
                          <a href="#/durak/${encodeURIComponent(p.id)}">${esc(p.name)}</a>
                        </h2>
                        ${
                          p.address
                            ? `<div class="map-place-addr" style="margin-top:3px;">${esc(p.address)}</div>`
                            : ''
                        }
                      </div>
                      <div class="nearby-actions">
                        <a class="btn btn-secondary btn-sm" href="#/harita?yer=${encodeURIComponent(p.id)}">
                          <i data-lucide="map"></i>
                          <span>Haritada Gör</span>
                        </a>
                        <a class="btn btn-ghost btn-sm" href="#/durak/${encodeURIComponent(p.id)}">
                          <span>Detay</span>
                        </a>
                        <button
                          type="button"
                          class="btn btn-sm ${inRoute ? 'btn-route-active' : 'btn-primary'}"
                          data-toggle-route="${esc(p.id)}"
                        >
                          <i data-lucide="${inRoute ? 'check' : 'plus'}"></i>
                          <span>${inRoute ? 'Rotada' : 'Rotaya Ekle'}</span>
                        </button>
                      </div>
                    </article>
                  `;
                })
                .join('')}
            </div>
          `;

      bodyHtml = statusBar + filterBar + listHtml;
    }

    container.innerHTML = `
      <div class="container nearby-page">
        <div class="nearby-header">
          <div>
            <span class="eyebrow">YAKININDAKİ DURAKLAR</span>
            <h1 class="heading-section" style="margin-top:8px;">Çevremi Keşfet</h1>
            <p class="section-subtitle">
              Konumuna en yakın Çanakkale duraklarını mesafe sırasına göre incele.
            </p>
          </div>
          <a class="btn btn-secondary" href="#/harita">
            <i data-lucide="map"></i>
            <span>Harita Görünümüne Geç</span>
          </a>
        </div>

        ${bodyHtml}
      </div>
    `;

    refreshIcons(container);
    bindActions();
  }

  function bindActions() {
    container.querySelector('#retry-location-btn')?.addEventListener('click', () => {
      requestUserLocation();
    });
    container.querySelector('#use-center-btn')?.addEventListener('click', () => {
      useCanakkaleCenter();
    });
    container.querySelectorAll('[data-nearby-cat]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const nextCat = btn.getAttribute('data-nearby-cat') || '';
        state.category = state.category === nextCat ? '' : nextCat;
        render();
      });
    });
  }

  requestUserLocation();
  const unsubPlaces = placesRepo.subscribe(() => {
    if (isActive) {
      render();
    } else {
      needsRender = true;
    }
  });
  const unsubRoute = routeStore.subscribe(() => {
    if (isActive) {
      render();
    } else {
      needsRender = true;
    }
  });

  return {
    onActivate() {
      isActive = true;
      if (needsRender) {
        needsRender = false;
        render();
      }
    },
    onDeactivate() {
      isActive = false;
    },
    destroy() {
      disposed = true;
      isActive = false;
      locationReqId++;
      unsubPlaces();
      unsubRoute();
    },
  };
}
