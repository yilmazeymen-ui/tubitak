/**
 * 2. Harita Görünümü (Map View)
 *
 * Leaflet + MarkerCluster kullanarak tüm gerçek backend duraklarını
 * sade harita üzerinde ve tıklanabilir bilgi penceresiyle sunar.
 */

import { normalizeTr, placesRepo } from '../api.js';
import { loadDevPalette } from '../devPalette.js';
import { routeStore } from '../routeStore.js';
import { themeStore } from '../themeStore.js';
import {
  CANAKKALE_BOUNDS,
  CANAKKALE_CENTER,
  createBaseTileLayer,
  esc,
  refreshIcons,
  renderPlaceImage,
} from '../ui.js?v=6';

const MAP_ICON_KEYS = new Set([
  'mosque',
  'churchSynagogue',
  'stateBuilding',
  'civilStructure',
  'castle',
  'bazaar',
  'cemetery',
  'monument',
]);

function getCategoryMarkerIconUrl(categoryKey, isDark) {
  const key = MAP_ICON_KEYS.has(categoryKey) ? categoryKey : 'monument';
  const themeDir = isDark ? 'dark' : 'light';
  return `./assets/icons/map/${themeDir}/${key}.svg`;
}

function renderPopupBackgroundSvg() {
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

function formatAudioTime(sec) {
  if (!Number.isFinite(sec) || sec < 0) return '0:00';
  const total = Math.floor(sec);
  const m = Math.floor(total / 60);
  const s = total % 60;
  return `${m}:${String(s).padStart(2, '0')}`;
}

export function mountMapView(container, queryParams) {
  const state = {
    query: queryParams.get('q') || '',
    category: queryParams.get('kategori') || '',
    selectedId: queryParams.get('yer') || null,
    satellite: false,
  };

  let map = null;
  let tileLayer = null;
  let clusterGroup = null;
  let markersById = new Map();
  let hasInitialFit = false;
  let activeSuggestionIdx = -1;
  let renderedPopupId = null;
  let popupExitTimer = null;

  const prefersReduced =
    typeof window !== 'undefined' &&
    window.matchMedia &&
    window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  let isSearchEntering = !prefersReduced;
  let revealFrame1 = 0;
  let revealFrame2 = 0;
  let revealTimeout = null;
  let glassRaf = 0;
  let glassAnimUntil = 0;
  let isActive = true;
  let needsSync = false;
  let updateUnifiedGlassPathFn = null;
  let pumpUnifiedGlassFn = null;
  let syncHeaderNotchFn = null;
  let clearSearchBarFn = null;
  let applyQueryParamsFn = null;

  container.innerHTML = `
    <div class="map-workspace">
      <div class="map-canvas-wrap">
        <div id="explore-map" class="map-street-tone" role="application" aria-label="Çanakkale etkileşimli turizm haritası"></div>

        <!-- Üst bar + birleşik arama çıkıntısı için tek parça blur cam katmanı -->
        <svg class="map-glass-clip-svg" width="0" height="0" aria-hidden="true">
          <defs>
            <clipPath id="map-glass-clip" clipPathUnits="userSpaceOnUse">
              <path id="map-glass-clip-path" d="M 0 0 H 2000 V 74 H 0 Z"></path>
            </clipPath>
          </defs>
        </svg>
        <div id="map-unified-glass" class="map-unified-glass" aria-hidden="true"></div>

        <!-- Üst orta kompakt arama çubuğu -->
        <div class="map-floating-search ${state.query ? 'has-value' : ''} ${isSearchEntering ? 'is-entering' : ''}" role="search" aria-label="Haritada konum ara">
          <i data-lucide="search" class="map-search-icon" aria-hidden="true"></i>
          <label for="map-search-input" class="sr-only">Konum ara</label>
          <input
            id="map-search-input"
            class="map-search-input"
            type="text"
            value="${esc(state.query)}"
            placeholder="Konum ara..."
            autocomplete="off"
          >
          <button
            type="button"
            id="map-search-clear"
            class="map-search-clear"
            aria-label="Aramayı temizle"
            title="Temizle"
            ${state.query ? '' : 'hidden'}
          >
            <i data-lucide="x" aria-hidden="true"></i>
          </button>
        </div>

        <!-- Arama çubuğu kapalıyken seçili kategoriyi gösteren sade rozet -->
        <div id="map-active-cat-pill" class="map-active-cat-pill" aria-live="polite"></div>

        <!-- Arama çubuğu büyüdüğünde hemen altında açılan kategoriler -->
        <div id="map-category-bar" class="map-category-bar" role="group" aria-label="Kategori filtreleri"></div>

        <!-- Yazmaya başlayınca açılan canlı arama önerileri -->
        <div id="map-search-suggestions" class="map-search-suggestions" role="listbox" aria-label="Arama önerileri"></div>

        <!-- Harita kontrolleri -->
        <div class="map-controls" aria-label="Harita kontrolleri">
          <button type="button" id="ctrl-zoom-in" class="map-ctrl-btn" title="Yakınlaştır" aria-label="Yakınlaştır">
            <i data-lucide="plus"></i>
          </button>
          <button type="button" id="ctrl-zoom-out" class="map-ctrl-btn" title="Uzaklaştır" aria-label="Uzaklaştır">
            <i data-lucide="minus"></i>
          </button>
          <button type="button" id="ctrl-layer" class="map-ctrl-btn" title="Uydu / Harita görünümü" aria-label="Uydu görünümü">
            <i data-lucide="layers"></i>
          </button>
          <button type="button" id="ctrl-fit" class="map-ctrl-btn" title="Tüm durakları sığdır" aria-label="Tüm durakları göster">
            <i data-lucide="maximize-2"></i>
          </button>
        </div>

        <!-- Seçili durak popup kartı -->
        <div id="map-popup-host"></div>
      </div>
    </div>
  `;

  refreshIcons(container);
  initMap();
  bindStaticEvents();
  syncAll();

  function initMap() {
    const mapEl = container.querySelector('#explore-map');
    if (!mapEl || typeof L === 'undefined') return;

    map = L.map(mapEl, {
      center: CANAKKALE_CENTER,
      zoom: 14,
      minZoom: 10,
      maxZoom: 20,
      maxBounds: CANAKKALE_BOUNDS,
      maxBoundsViscosity: 0.7,
      zoomControl: false,
      attributionControl: false,
    });

    tileLayer = createBaseTileLayer(false).addTo(map);

    if (typeof L.markerClusterGroup === 'function') {
      clusterGroup = L.markerClusterGroup({
        maxClusterRadius: 80,
        spiderfyOnMaxZoom: true,
        showCoverageOnHover: false,
        iconCreateFunction(cluster) {
          const count = cluster.getChildCount();
          const children = cluster.getAllChildMarkers();
          const isDark = themeStore.isDark || state.satellite;

          const uniqueKeys = [];
          for (const m of children) {
            const k = m.options?.categoryKey || 'monument';
            if (!uniqueKeys.includes(k)) {
              uniqueKeys.push(k);
              if (uniqueKeys.length === 2) break;
            }
          }
          if (uniqueKeys.length === 1) {
            uniqueKeys.push(uniqueKeys[0]);
          } else if (uniqueKeys.length === 0) {
            uniqueKeys.push('monument', 'castle');
          }

          const leftUrl = getCategoryMarkerIconUrl(uniqueKeys[0], isDark);
          const rightUrl = getCategoryMarkerIconUrl(uniqueKeys[1], isDark);

          return L.divIcon({
            html: `
              <div class="atlas-cluster-stack">
                <img class="atlas-cluster-card is-left" src="${leftUrl}" alt="" draggable="false">
                <img class="atlas-cluster-card is-right" src="${rightUrl}" alt="" draggable="false">
                <div class="atlas-cluster-badge">+${count}</div>
              </div>
            `,
            className: '',
            iconSize: [64, 52],
            iconAnchor: [32, 30],
          });
        },
      });
      map.addLayer(clusterGroup);
    } else {
      clusterGroup = L.layerGroup().addTo(map);
    }

    map.on('click', () => {
      if (state.selectedId) {
        selectPlace(null, false);
      }
    });
  }

  function getFiltered() {
    return placesRepo.filter({
      query: state.query,
      category: state.category,
    });
  }

  function getSearchSuggestions(rawQuery) {
    const q = normalizeTr(String(rawQuery || '').trim());
    if (!q) return [];

    const pool = state.category
      ? placesRepo.places.filter((p) => p.categoryKey === state.category)
      : placesRepo.places;

    const scored = [];
    for (const place of pool) {
      const nameNorm = normalizeTr(place.name);
      const words = nameNorm.split(/\s+/);
      let rank = -1;

      if (nameNorm.startsWith(q)) {
        rank = 0;
      } else if (words.some((w) => w.startsWith(q))) {
        rank = 1;
      } else if (nameNorm.includes(q)) {
        rank = 2;
      } else {
        const hay = normalizeTr(`${place.subtitle} ${place.categoryLabel} ${place.address} ${place.summary}`);
        if (hay.includes(q)) rank = 3;
      }

      if (rank >= 0) {
        scored.push({ place, rank, nameNorm });
      }
    }

    scored.sort((a, b) => a.rank - b.rank || a.nameNorm.localeCompare(b.nameNorm, 'tr'));
    return scored.slice(0, 6).map((s) => s.place);
  }

  function renderSuggestions() {
    const box = container.querySelector('#map-search-suggestions');
    if (!box) return;
    const raw = state.query.trim();
    if (!raw) {
      box.innerHTML = '';
      activeSuggestionIdx = -1;
      return;
    }

    const items = getSearchSuggestions(raw);
    if (!items.length) {
      box.innerHTML = `<div class="map-suggestion-empty">Eşleşen konum bulunamadı</div>`;
      activeSuggestionIdx = -1;
      return;
    }

    if (activeSuggestionIdx >= items.length) activeSuggestionIdx = -1;

    box.innerHTML = items
      .map((place, idx) => {
        const photo = place.photos[0] || null;
        return `
          <button
            type="button"
            class="map-suggestion-item ${idx === activeSuggestionIdx ? 'is-highlighted' : ''}"
            role="option"
            aria-selected="${idx === activeSuggestionIdx}"
            data-suggest-id="${esc(place.id)}"
          >
            <span class="map-suggestion-thumb">
              ${renderPlaceImage(photo, place.name)}
            </span>
            <span class="map-suggestion-name">${esc(place.name)}</span>
          </button>
        `;
      })
      .join('');

    refreshIcons(box);
  }

  function syncAll() {
    renderCategoryBar();
    renderSuggestions();
    const filtered = getFiltered();
    renderMarkers(filtered);
    renderPopup();

    if (!hasInitialFit && placesRepo.places.length > 0 && map) {
      hasInitialFit = true;
      if (state.selectedId) {
        const selected = placesRepo.findById(state.selectedId);
        if (selected) {
          map.setView([selected.lat, selected.lng], 16, { animate: false });
          return;
        }
      }
      fitToPlaces(filtered, false);
    }
  }

  function renderCategoryBar() {
    const bar = container.querySelector('#map-category-bar');
    if (bar) {
      const categories = placesRepo.getAvailableCategories();
      if (!categories.length) {
        bar.innerHTML = '';
      } else {
        bar.innerHTML = `
          <button type="button" class="map-cat-chip ${!state.category ? 'is-active' : ''}" data-map-cat="">
            Tümü
          </button>
          ${categories
            .map(
              (c) => `
                <button type="button" class="map-cat-chip ${state.category === c.key ? 'is-active' : ''}" data-map-cat="${esc(c.key)}">
                  ${esc(c.label)}
                </button>
              `
            )
            .join('')}
        `;
      }
    }

    const activePill = container.querySelector('#map-active-cat-pill');
    if (activePill) {
      if (!state.category) {
        activePill.innerHTML = '';
      } else {
        const cat = placesRepo.getAvailableCategories().find((c) => c.key === state.category);
        const label = cat ? cat.label : state.category;
        activePill.innerHTML = `
          <button
            type="button"
            class="map-cat-chip is-active map-active-cat-btn"
            data-clear-cat
            aria-label="${esc(label)} filtresini kaldır"
            title="Filtreyi kaldırmak için tıklayın"
          >
            <span>${esc(label)}</span>
            <i data-lucide="x" aria-hidden="true"></i>
          </button>
        `;
        refreshIcons(activePill);
      }
    }
  }

  function renderMarkers(filtered) {
    if (!map || !clusterGroup) return;
    clusterGroup.clearLayers();
    markersById.clear();

    const isDark = themeStore.isDark || state.satellite;

    for (const place of filtered) {
      const inRoute = routeStore.contains(place.id);
      const isSelected = state.selectedId === place.id;
      const iconUrl = getCategoryMarkerIconUrl(place.categoryKey, isDark);

      const icon = L.divIcon({
        html: `<div class="atlas-category-pin ${inRoute ? 'is-in-route' : ''} ${isSelected ? 'is-selected' : ''}"><img src="${iconUrl}" alt="${esc(place.categoryLabel)}" draggable="false"></div>`,
        className: '',
        iconSize: [40, 48],
        iconAnchor: [20, 44],
      });

      const marker = L.marker([place.lat, place.lng], {
        icon,
        categoryKey: place.categoryKey,
      });
      marker.bindTooltip(esc(place.name), {
        direction: 'top',
        offset: [0, -40],
        className: 'atlas-tooltip',
      });
      marker.on('click', (e) => {
        L.DomEvent.stopPropagation(e);
        selectPlace(place.id, true);
      });

      clusterGroup.addLayer(marker);
      markersById.set(place.id, marker);
    }
  }

  function buildPopupCardHtml(place, inRoute, extraClass = '') {
    const photos = Array.isArray(place.photos) ? place.photos : [];
    const photo = photos[0] || null;
    const hasGallery = photos.length > 1;
    return `
      <div class="map-popup-card ${extraClass}">
        ${renderPopupBackgroundSvg()}
        <div class="map-popup-inner">
          <div class="map-popup-top">
            <div class="map-place-cat">${esc(place.categoryLabel)}</div>
            <button type="button" class="map-popup-close" id="popup-close-btn" aria-label="Kapat">
              <i data-lucide="x" style="width:16px;height:16px;"></i>
            </button>
          </div>
          <div class="map-popup-media">
            <div class="map-popup-media-stage">
              ${renderPlaceImage(photo, place.name)}
            </div>
            ${
              hasGallery
                ? `
                  <div class="map-popup-media-nav">
                    <button type="button" class="map-popup-media-btn is-prev" data-photo-nav="-1" aria-label="Önceki görsel">
                      <i data-lucide="chevron-left" aria-hidden="true"></i>
                    </button>
                    <button type="button" class="map-popup-media-btn is-next" data-photo-nav="1" aria-label="Sonraki görsel">
                      <i data-lucide="chevron-right" aria-hidden="true"></i>
                    </button>
                  </div>
                  <div class="map-popup-media-bars" role="tablist" aria-label="Görsel göstergeleri">
                    ${photos
                      .map(
                        (_, idx) => `
                          <button
                            type="button"
                            class="map-popup-media-bar ${idx === 0 ? 'is-active' : ''}"
                            data-photo-idx="${idx}"
                            role="tab"
                            aria-selected="${idx === 0}"
                            aria-label="Görsel ${idx + 1}"
                          ></button>
                        `
                      )
                      .join('')}
                  </div>
                `
                : ''
            }
          </div>
          <div class="map-popup-body">
            <h2 class="heading-card">${esc(place.name)}</h2>
            <p class="map-popup-summary">${esc(place.summary || place.subtitle)}</p>
            ${
              place.arAudioTrack?.url
                ? `
                  <div class="map-popup-audio" data-audio-player>
                    <audio preload="metadata" src="${esc(place.arAudioTrack.url)}"></audio>
                    <button type="button" class="map-audio-play" data-audio-toggle aria-label="Sesli rehberi oynat">
                      <i data-lucide="play" aria-hidden="true"></i>
                    </button>
                    <div class="map-audio-main">
                      <div class="map-audio-meta">
                        <span class="map-audio-label">
                          <i data-lucide="headphones" aria-hidden="true"></i>
                          <span>Sesli Rehber</span>
                        </span>
                        <span class="map-audio-time" data-audio-time>0:00</span>
                      </div>
                      <div class="map-audio-track" data-audio-track role="slider" aria-label="Ses konumu" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0" tabindex="0">
                        <div class="map-audio-fill" data-audio-fill></div>
                      </div>
                    </div>
                  </div>
                `
                : ''
            }
          </div>
          <div class="map-popup-actions">
            <a class="btn btn-primary btn-sm" href="#/durak/${encodeURIComponent(place.id)}">
              <span>Detayları Gör</span>
            </a>
            <button
              type="button"
              class="btn btn-sm ${inRoute ? 'btn-route-active' : 'btn-secondary'}"
              data-toggle-route="${esc(place.id)}"
            >
              <i data-lucide="${inRoute ? 'check' : 'plus'}"></i>
              <span>${inRoute ? 'Rotada' : 'Rotama Ekle'}</span>
            </button>
          </div>
        </div>
      </div>
    `;
  }

  function pausePopupAudio(root = container) {
    root?.querySelectorAll('.map-popup-audio audio').forEach((audio) => {
      try {
        audio.pause();
      } catch {}
    });
  }

  function launchDetailCurtainTransition(targetHref, cardEl) {
    if (document.querySelector('.map-detail-curtain')) return;
    pausePopupAudio(cardEl || container);

    const curtain = document.createElement('div');
    curtain.className = 'map-detail-curtain';
    curtain.setAttribute('aria-hidden', 'true');
    curtain.innerHTML = `
      <div class="map-curtain-stripe"></div>
      <div class="map-curtain-panel">
        ${renderPopupBackgroundSvg()}
      </div>
    `;
    document.body.appendChild(curtain);

    if (cardEl) {
      cardEl.classList.add('is-curtain-launching');
    }

    setTimeout(() => {
      window.__skipNextRouteTransition = true;
      window.location.hash = targetHref;
      if (cardEl) {
        cardEl.classList.remove('is-curtain-launching');
      }
      requestAnimationFrame(() => {
        requestAnimationFrame(() => {
          curtain.classList.add('is-revealing');
          setTimeout(() => {
            curtain.remove();
          }, 280);
        });
      });
    }, 580);
  }

  function bindPopupCardEvents(cardEl, place) {
    if (!cardEl) return;
    cardEl.querySelector('#popup-close-btn')?.addEventListener('click', () => {
      selectPlace(null, false);
    });

    const detailLink = cardEl.querySelector('.map-popup-actions a[href^="#/durak/"]');
    detailLink?.addEventListener('click', (e) => {
      if (prefersReduced || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) {
        return;
      }
      e.preventDefault();
      const href = detailLink.getAttribute('href');
      if (href) {
        launchDetailCurtainTransition(href, cardEl);
      }
    });

    const photos = Array.isArray(place.photos) ? place.photos : [];
    if (photos.length > 1) {
      let photoIdx = 0;
      const stage = cardEl.querySelector('.map-popup-media-stage');
      const bars = Array.from(cardEl.querySelectorAll('[data-photo-idx]'));

      const showPhoto = (nextIdx) => {
        photoIdx = (nextIdx + photos.length) % photos.length;
        if (stage) {
          stage.innerHTML = renderPlaceImage(photos[photoIdx], place.name);
        }
        bars.forEach((bar, idx) => {
          const isActive = idx === photoIdx;
          bar.classList.toggle('is-active', isActive);
          bar.setAttribute('aria-selected', String(isActive));
        });
      };

      cardEl.querySelectorAll('[data-photo-nav]').forEach((btn) => {
        btn.addEventListener('click', (e) => {
          e.stopPropagation();
          const dir = Number(btn.getAttribute('data-photo-nav')) || 1;
          showPhoto(photoIdx + dir);
        });
      });

      bars.forEach((bar) => {
        bar.addEventListener('click', (e) => {
          e.stopPropagation();
          const idx = Number(bar.getAttribute('data-photo-idx'));
          if (Number.isFinite(idx)) showPhoto(idx);
        });
      });
    }

    const player = cardEl.querySelector('[data-audio-player]');
    if (player) {
      const audio = player.querySelector('audio');
      const toggleBtn = player.querySelector('[data-audio-toggle]');
      const timeEl = player.querySelector('[data-audio-time]');
      const trackEl = player.querySelector('[data-audio-track]');
      const fillEl = player.querySelector('[data-audio-fill]');

      const syncAudioUi = () => {
        if (!audio) return;
        const isPlaying = !audio.paused && !audio.ended;
        player.classList.toggle('is-playing', isPlaying);
        if (toggleBtn) {
          toggleBtn.setAttribute('aria-label', isPlaying ? 'Sesli rehberi duraklat' : 'Sesli rehberi oynat');
          toggleBtn.innerHTML = `<i data-lucide="${isPlaying ? 'pause' : 'play'}" aria-hidden="true"></i>`;
          refreshIcons(toggleBtn);
        }
      };

      const syncProgress = () => {
        if (!audio) return;
        const dur = Number.isFinite(audio.duration) && audio.duration > 0 ? audio.duration : 0;
        const cur = audio.currentTime || 0;
        const pct = dur ? Math.min(100, Math.max(0, (cur / dur) * 100)) : 0;
        if (fillEl) fillEl.style.width = `${pct}%`;
        if (trackEl) trackEl.setAttribute('aria-valuenow', String(Math.round(pct)));
        if (timeEl) {
          timeEl.textContent = dur ? `${formatAudioTime(cur)} / ${formatAudioTime(dur)}` : formatAudioTime(cur);
        }
      };

      toggleBtn?.addEventListener('click', (e) => {
        e.stopPropagation();
        if (!audio) return;
        if (audio.paused) {
          audio.play().catch(() => {});
        } else {
          audio.pause();
        }
      });

      trackEl?.addEventListener('click', (e) => {
        e.stopPropagation();
        if (!audio || !Number.isFinite(audio.duration) || audio.duration <= 0) return;
        const rect = trackEl.getBoundingClientRect();
        const ratio = Math.min(1, Math.max(0, (e.clientX - rect.left) / rect.width));
        audio.currentTime = ratio * audio.duration;
        syncProgress();
      });

      audio?.addEventListener('play', syncAudioUi);
      audio?.addEventListener('pause', syncAudioUi);
      audio?.addEventListener('ended', () => {
        syncAudioUi();
        syncProgress();
      });
      audio?.addEventListener('loadedmetadata', syncProgress);
      audio?.addEventListener('timeupdate', syncProgress);
    }
  }

  function renderPopup() {
    const host = container.querySelector('#map-popup-host');
    if (!host) return;
    const place = state.selectedId ? placesRepo.findById(state.selectedId) : null;
    if (!place) {
      renderedPopupId = null;
      pausePopupAudio(host);
      const existing = host.querySelector('.map-popup-overlay');
      if (!existing || prefersReduced) {
        clearTimeout(popupExitTimer);
        popupExitTimer = null;
        host.innerHTML = '';
        return;
      }
      if (!existing.classList.contains('is-closing')) {
        existing.classList.remove('is-static');
        existing.querySelectorAll('.map-popup-card.is-exiting').forEach((el) => el.remove());
        existing.querySelectorAll('.map-popup-card.is-switching-in').forEach((el) => el.classList.remove('is-switching-in'));
        existing.classList.add('is-closing');
        clearTimeout(popupExitTimer);
        popupExitTimer = setTimeout(() => {
          popupExitTimer = null;
          if (!state.selectedId) {
            host.innerHTML = '';
          }
        }, 430);
      }
      return;
    }

    clearTimeout(popupExitTimer);
    popupExitTimer = null;

    const prevId = renderedPopupId;
    const isSamePlace = prevId === place.id;
    renderedPopupId = place.id;
    const inRoute = routeStore.contains(place.id);

    const existingOverlay = host.querySelector('.map-popup-overlay:not(.is-closing)');
    const existingSlot = existingOverlay?.querySelector('.map-popup-card-slot');

    if (existingOverlay && existingSlot) {
      existingOverlay.setAttribute('aria-label', place.name);

      if (isSamePlace) {
        const currentCard = existingSlot.querySelector('.map-popup-card:not(.is-exiting)');
        const routeBtn = currentCard?.querySelector('[data-toggle-route]');
        if (routeBtn) {
          routeBtn.className = `btn btn-sm ${inRoute ? 'btn-route-active' : 'btn-secondary'}`;
          routeBtn.innerHTML = `
            <i data-lucide="${inRoute ? 'check' : 'plus'}"></i>
            <span>${inRoute ? 'Rotada' : 'Rotama Ekle'}</span>
          `;
          refreshIcons(routeBtn);
          return;
        }
      }

      if (!isSamePlace && !prefersReduced) {
        existingSlot.querySelectorAll('.map-popup-card.is-exiting').forEach((el) => el.remove());
        const oldCard = existingSlot.querySelector('.map-popup-card');
        if (oldCard) {
          pausePopupAudio(oldCard);
          oldCard.classList.remove('is-switching-in');
          oldCard.classList.add('is-exiting');
          oldCard.removeAttribute('id');
          oldCard.querySelector('#popup-close-btn')?.removeAttribute('id');
          setTimeout(() => oldCard.remove(), 380);
        }

        const tpl = document.createElement('template');
        tpl.innerHTML = buildPopupCardHtml(place, inRoute, 'is-switching-in').trim();
        const newCard = tpl.content.firstElementChild;
        existingSlot.appendChild(newCard);
        refreshIcons(newCard);
        bindPopupCardEvents(newCard, place);
        return;
      }
    }

    host.innerHTML = `
      <div class="map-popup-overlay ${isSamePlace ? 'is-static' : ''}" role="dialog" aria-label="${esc(place.name)}">
        <div class="map-popup-wedge" aria-hidden="true"></div>
        <div class="map-popup-stripe" aria-hidden="true"></div>
        <div class="map-popup-card-slot">
          ${buildPopupCardHtml(place, inRoute)}
        </div>
      </div>
    `;

    refreshIcons(host);
    bindPopupCardEvents(host.querySelector('.map-popup-card'), place);
  }

  function selectPlace(id, focusMap = true) {
    state.selectedId = id;
    if (!id) {
      clearSearchBarFn?.();
    }
    const filtered = getFiltered();
    renderMarkers(filtered);
    renderPopup();

    if (id && focusMap && map) {
      const place = placesRepo.findById(id);
      if (place) {
        const targetZoom = Math.max(map.getZoom(), 16);
        const mapWidth = map.getSize().x;
        if (mapWidth > 768) {
          const targetPoint = map.project([place.lat, place.lng], targetZoom);
          targetPoint.x -= Math.round(mapWidth * 0.14);
          const offsetLatLng = map.unproject(targetPoint, targetZoom);
          map.flyTo(offsetLatLng, targetZoom, { duration: 0.45 });
        } else {
          map.flyTo([place.lat, place.lng], targetZoom, { duration: 0.45 });
        }
      }
    }
  }

  function fitToPlaces(places, animate = true) {
    if (!map) return;
    if (!places.length) {
      map.setView(CANAKKALE_CENTER, 14, { animate });
      return;
    }
    if (places.length === 1) {
      map.setView([places[0].lat, places[0].lng], 16, { animate });
      return;
    }
    const bounds = L.latLngBounds(places.map((p) => [p.lat, p.lng]));
    map.fitBounds(bounds, { padding: [48, 48], maxZoom: 16, animate });
  }

  function bindStaticEvents() {
    const searchWrap = container.querySelector('.map-floating-search');
    const searchInput = container.querySelector('#map-search-input');
    const searchClear = container.querySelector('#map-search-clear');
    const categoryBar = container.querySelector('#map-category-bar');
    const activeCatPill = container.querySelector('#map-active-cat-pill');
    const suggestionsBox = container.querySelector('#map-search-suggestions');
    const siteHeader = document.getElementById('site-header');
    const glassClipPath = container.querySelector('#map-glass-clip-path');

    const updateUnifiedGlassPath = () => {
      if (!glassClipPath || !siteHeader) return;
      const w = Math.ceil(window.innerWidth);
      const hRect = siteHeader.getBoundingClientRect();
      const h = Math.round(hRect.height || 74);
      const isDetached = siteHeader.classList.contains('is-search-detached');

      if (!isDetached && searchWrap && !isSearchEntering) {
        const sRect = searchWrap.getBoundingClientRect();
        const x1 = sRect.left;
        const x2 = sRect.right;
        const y2 = sRect.bottom;
        const radius = Math.min(20, Math.max(0, y2 - h), (x2 - x1) / 2);
        if (y2 > h + 1 && x2 > x1 + 2) {
          glassClipPath.setAttribute(
            'd',
            `M 0 0 H ${w} V ${h} H ${x2} V ${y2 - radius} A ${radius} ${radius} 0 0 1 ${x2 - radius} ${y2} H ${x1 + radius} A ${radius} ${radius} 0 0 1 ${x1} ${y2 - radius} V ${h} H 0 Z`
          );
          return;
        }
      }

      glassClipPath.setAttribute('d', `M 0 0 H ${w} V ${h} H 0 Z`);
    };

    const pumpUnifiedGlass = (durationMs = 450) => {
      const now = performance.now();
      glassAnimUntil = Math.max(glassAnimUntil, now + durationMs);
      if (glassRaf) return;
      const tick = () => {
        updateUnifiedGlassPath();
        if (performance.now() < glassAnimUntil) {
          glassRaf = requestAnimationFrame(tick);
        } else {
          glassRaf = 0;
        }
      };
      glassRaf = requestAnimationFrame(tick);
    };

    updateUnifiedGlassPathFn = updateUnifiedGlassPath;
    pumpUnifiedGlassFn = pumpUnifiedGlass;

    const syncHeaderNotch = () => {
      if (!isActive) return;
      const header = document.getElementById('site-header');
      if (!header || !searchWrap) return;
      const isFocused =
        searchWrap.contains(document.activeElement) ||
        Boolean(categoryBar?.contains(document.activeElement)) ||
        Boolean(suggestionsBox?.contains(document.activeElement));
      const hasVal = Boolean(state.query.trim());
      const isExpanded = isFocused || hasVal;
      const showSuggestions = !isSearchEntering && isFocused && hasVal;
      const showCategories = !isSearchEntering && isExpanded && !showSuggestions;
      const showActiveCatPill = !isSearchEntering && !isExpanded && Boolean(state.category);
      header.classList.toggle('is-search-detached', isSearchEntering || isExpanded);
      categoryBar?.classList.toggle('is-open', showCategories);
      suggestionsBox?.classList.toggle('is-open', showSuggestions);
      activeCatPill?.classList.toggle('is-visible', showActiveCatPill);
      pumpUnifiedGlass(450);
    };

    syncHeaderNotchFn = syncHeaderNotch;
    syncHeaderNotch();
    window.addEventListener('resize', updateUnifiedGlassPath);

    applyQueryParamsFn = (nextParams) => {
      if (!nextParams) return;
      const hasQ = nextParams.has('q');
      const hasCat = nextParams.has('kategori');
      const hasPlace = nextParams.has('yer');
      if (!hasQ && !hasCat && !hasPlace) return;

      if (hasQ) {
        const q = nextParams.get('q') || '';
        state.query = q;
        if (searchInput) searchInput.value = q;
        if (searchClear) searchClear.hidden = !q.trim();
        searchWrap?.classList.toggle('has-value', Boolean(q.trim()));
      }
      if (hasCat) {
        state.category = nextParams.get('kategori') || '';
      }

      renderCategoryBar();
      renderSuggestions();
      syncHeaderNotch();

      if (hasPlace) {
        const placeId = nextParams.get('yer') || null;
        if (placeId) {
          selectPlace(placeId, true);
          return;
        }
      }

      const filtered = getFiltered();
      if (state.selectedId && !filtered.some((p) => p.id === state.selectedId)) {
        state.selectedId = null;
      }
      renderMarkers(filtered);
      renderPopup();
      if (filtered.length > 0) {
        fitToPlaces(filtered, true);
      }
    };

    clearSearchBarFn = () => {
      const hasVal = Boolean(state.query.trim());
      const isFocused = Boolean(searchWrap?.contains(document.activeElement));
      if (!hasVal && !isFocused) return;
      state.query = '';
      activeSuggestionIdx = -1;
      if (searchInput) {
        searchInput.value = '';
        searchInput.blur();
      }
      if (searchClear) searchClear.hidden = true;
      searchWrap?.classList.remove('has-value');
      renderSuggestions();
      syncHeaderNotch();
    };

    searchWrap?.addEventListener('mouseenter', () => {
      siteHeader?.classList.add('is-search-hovered');
      activeCatPill?.classList.add('is-shifted');
      pumpUnifiedGlass(360);
    });

    searchWrap?.addEventListener('mouseleave', () => {
      siteHeader?.classList.remove('is-search-hovered');
      activeCatPill?.classList.remove('is-shifted');
      pumpUnifiedGlass(360);
    });

    activeCatPill?.addEventListener('click', (e) => {
      if (!e.target.closest('[data-clear-cat]')) return;
      state.category = '';
      renderCategoryBar();
      renderSuggestions();
      const filtered = getFiltered();
      renderMarkers(filtered);
      renderPopup();
      syncHeaderNotch();
    });

    let selectOnNextMouseUp = false;

    searchWrap?.addEventListener('click', (e) => {
      if (!e.target.closest('#map-search-clear') && document.activeElement !== searchInput) {
        searchInput?.focus();
      }
    });

    searchInput?.addEventListener('focus', () => {
      if (searchInput.value) {
        searchInput.select();
        selectOnNextMouseUp = true;
      }
    });

    searchInput?.addEventListener('mouseup', (e) => {
      if (selectOnNextMouseUp) {
        e.preventDefault();
        selectOnNextMouseUp = false;
      }
    });

    searchWrap?.addEventListener('focusin', syncHeaderNotch);
    searchWrap?.addEventListener('focusout', () => {
      selectOnNextMouseUp = false;
      requestAnimationFrame(syncHeaderNotch);
    });

    categoryBar?.addEventListener('mousedown', (e) => {
      e.preventDefault();
    });

    suggestionsBox?.addEventListener('mousedown', (e) => {
      e.preventDefault();
    });

    const pickSuggestion = (placeId) => {
      const place = placesRepo.findById(placeId);
      if (!place) return;
      state.query = place.name;
      if (searchInput) searchInput.value = place.name;
      if (searchClear) searchClear.hidden = false;
      searchWrap?.classList.add('has-value');
      activeSuggestionIdx = -1;
      selectPlace(place.id, true);
      searchInput?.blur();
      syncHeaderNotch();
    };

    suggestionsBox?.addEventListener('click', (e) => {
      const btn = e.target.closest('[data-suggest-id]');
      if (!btn) return;
      pickSuggestion(btn.getAttribute('data-suggest-id'));
    });

    categoryBar?.addEventListener('click', (e) => {
      const btn = e.target.closest('[data-map-cat]');
      if (!btn) return;
      const nextCat = btn.getAttribute('data-map-cat') || '';
      state.category = state.category === nextCat ? '' : nextCat;
      renderCategoryBar();
      renderSuggestions();
      const filtered = getFiltered();
      if (state.selectedId && !filtered.some((p) => p.id === state.selectedId)) {
        state.selectedId = null;
      }
      renderMarkers(filtered);
      renderPopup();
      if (state.category && filtered.length > 0) {
        fitToPlaces(filtered, true);
      }
      searchInput?.focus();
    });

    const applySearch = (val, shouldFit = false) => {
      state.query = val;
      activeSuggestionIdx = -1;
      const hasVal = Boolean(val.trim());
      if (searchClear) searchClear.hidden = !hasVal;
      searchWrap?.classList.toggle('has-value', hasVal);
      renderSuggestions();
      syncHeaderNotch();
      const filtered = getFiltered();
      if (state.selectedId && !filtered.some((p) => p.id === state.selectedId)) {
        state.selectedId = null;
      }
      renderMarkers(filtered);
      renderPopup();
      if (shouldFit && filtered.length > 0) {
        if (filtered.length === 1) {
          selectPlace(filtered[0].id, true);
        } else {
          fitToPlaces(filtered, true);
        }
      }
    };

    searchInput?.addEventListener('input', (e) => {
      applySearch(e.target.value, false);
    });

    searchInput?.addEventListener('keydown', (e) => {
      const items = getSearchSuggestions(searchInput.value);
      if (e.key === 'ArrowDown' && items.length > 0) {
        e.preventDefault();
        activeSuggestionIdx = (activeSuggestionIdx + 1) % items.length;
        renderSuggestions();
        return;
      }
      if (e.key === 'ArrowUp' && items.length > 0) {
        e.preventDefault();
        activeSuggestionIdx = (activeSuggestionIdx - 1 + items.length) % items.length;
        renderSuggestions();
        return;
      }
      if (e.key === 'Enter') {
        e.preventDefault();
        if (activeSuggestionIdx >= 0 && items[activeSuggestionIdx]) {
          pickSuggestion(items[activeSuggestionIdx].id);
        } else if (items.length === 1) {
          pickSuggestion(items[0].id);
        } else {
          applySearch(searchInput.value, true);
        }
      } else if (e.key === 'Escape' && searchInput.value) {
        searchInput.value = '';
        applySearch('', false);
      }
    });

    searchClear?.addEventListener('click', () => {
      if (searchInput) {
        searchInput.value = '';
        searchInput.focus();
      }
      applySearch('', false);
    });

    container.querySelector('#ctrl-zoom-in')?.addEventListener('click', () => map?.zoomIn());
    container.querySelector('#ctrl-zoom-out')?.addEventListener('click', () => map?.zoomOut());
    container.querySelector('#ctrl-fit')?.addEventListener('click', () => fitToPlaces(getFiltered(), true));
    container.querySelector('#ctrl-layer')?.addEventListener('click', (e) => {
      if (!map) return;
      state.satellite = !state.satellite;
      e.currentTarget.classList.toggle('is-active', state.satellite);
      container.querySelector('#explore-map')?.classList.toggle('map-street-tone', !state.satellite);
      if (tileLayer) map.removeLayer(tileLayer);
      tileLayer = createBaseTileLayer(state.satellite).addTo(map);
      renderMarkers(getFiltered());
    });
  }

  const revealSearchBar = () => {
    if (!isActive || !isSearchEntering) return;
    isSearchEntering = false;
    const searchWrap = container.querySelector('.map-floating-search');
    if (!searchWrap) return;
    void searchWrap.offsetHeight;
    searchWrap.classList.remove('is-entering');
    const siteHeader = document.getElementById('site-header');
    const isFocused = searchWrap.contains(document.activeElement);
    const hasVal = Boolean(state.query.trim());
    siteHeader?.classList.toggle('is-search-detached', isFocused || hasVal);
    container
      .querySelector('#map-active-cat-pill')
      ?.classList.toggle('is-visible', !isFocused && !hasVal && Boolean(state.category));
    pumpUnifiedGlassFn?.(480);
  };

  const onRouteTransitionEnd = () => {
    window.removeEventListener('route-transition-end', onRouteTransitionEnd);
    clearTimeout(revealTimeout);
    revealTimeout = null;
    revealFrame1 = requestAnimationFrame(() => {
      revealSearchBar();
    });
  };

  const cancelSearchEnterTimers = () => {
    cancelAnimationFrame(revealFrame1);
    cancelAnimationFrame(revealFrame2);
    clearTimeout(revealTimeout);
    revealFrame1 = 0;
    revealFrame2 = 0;
    revealTimeout = null;
    window.removeEventListener('route-transition-end', onRouteTransitionEnd);
  };

  const startSearchEnterAnimation = () => {
    cancelSearchEnterTimers();
    if (prefersReduced) {
      isSearchEntering = false;
      container.querySelector('.map-floating-search')?.classList.remove('is-entering');
      return;
    }

    isSearchEntering = true;
    const searchWrap = container.querySelector('.map-floating-search');
    if (searchWrap) {
      searchWrap.classList.add('is-entering');
    }
    syncHeaderNotchFn?.();

    if (document.documentElement.classList.contains('route-vt-active')) {
      window.addEventListener('route-transition-end', onRouteTransitionEnd, { once: true });
      revealTimeout = setTimeout(onRouteTransitionEnd, 450);
    } else {
      revealFrame1 = requestAnimationFrame(() => {
        revealFrame2 = requestAnimationFrame(() => {
          revealSearchBar();
        });
      });
    }
  };

  if (isSearchEntering) {
    startSearchEnterAnimation();
  }

  const unsubPlaces = placesRepo.subscribe(() => {
    if (isActive) {
      syncAll();
    } else {
      needsSync = true;
    }
  });
  const unsubRoute = routeStore.subscribe(() => {
    if (isActive) {
      const filtered = getFiltered();
      renderMarkers(filtered);
      renderPopup();
    } else {
      needsSync = true;
    }
  });
  const unsubTheme = themeStore.subscribe(() => {
    if (isActive) {
      renderMarkers(getFiltered());
    } else {
      needsSync = true;
    }
  });

  return {
    onActivate(nextParams) {
      const wasActive = isActive;
      isActive = true;
      if (updateUnifiedGlassPathFn) {
        window.addEventListener('resize', updateUnifiedGlassPathFn);
      }
      if (needsSync) {
        needsSync = false;
        syncAll();
      }
      if (!wasActive) {
        startSearchEnterAnimation();
      } else {
        syncHeaderNotchFn?.();
      }
      if (map) {
        map.invalidateSize({ animate: false });
      }
      if (nextParams) {
        applyQueryParamsFn?.(nextParams);
      }
      requestAnimationFrame(() => {
        if (!isActive) return;
        map?.invalidateSize({ animate: false });
        updateUnifiedGlassPathFn?.();
      });
    },
    onDeactivate() {
      isActive = false;
      pausePopupAudio(container);
      cancelSearchEnterTimers();
      if (glassRaf) {
        cancelAnimationFrame(glassRaf);
        glassRaf = 0;
      }
      if (updateUnifiedGlassPathFn) {
        window.removeEventListener('resize', updateUnifiedGlassPathFn);
      }
      document
        .getElementById('site-header')
        ?.classList.remove('is-search-detached', 'is-search-hovered');
    },
    destroy() {
      isActive = false;
      pausePopupAudio(container);
      cancelSearchEnterTimers();
      if (glassRaf) cancelAnimationFrame(glassRaf);
      if (updateUnifiedGlassPathFn) window.removeEventListener('resize', updateUnifiedGlassPathFn);
      clearTimeout(popupExitTimer);
      document
        .getElementById('site-header')
        ?.classList.remove('is-search-detached', 'is-search-hovered');
      unsubPlaces();
      unsubRoute();
      unsubTheme();
      if (map) {
        map.remove();
        map = null;
      }
    },
  };
}
