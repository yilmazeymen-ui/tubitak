/**
 * 2. Harita Görünümü (Map View)
 *
 * Leaflet + MarkerCluster kullanarak tüm gerçek backend duraklarını
 * sade harita üzerinde ve tıklanabilir bilgi penceresiyle sunar.
 */

import { normalizeTr, placesRepo } from '../api.js';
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
  let updateUnifiedGlassPathFn = null;
  let pumpUnifiedGlassFn = null;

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

  function renderPopup() {
    const host = container.querySelector('#map-popup-host');
    if (!host) return;
    const place = state.selectedId ? placesRepo.findById(state.selectedId) : null;
    if (!place) {
      host.innerHTML = '';
      return;
    }

    const inRoute = routeStore.contains(place.id);
    const photo = place.photos[0] || null;

    host.innerHTML = `
      <div class="map-popup-card" role="dialog" aria-label="${esc(place.name)}">
        <div class="map-popup-media">
          ${renderPlaceImage(photo, place.name)}
          <button type="button" class="map-popup-close" id="popup-close-btn" aria-label="Kapat">
            <i data-lucide="x" style="width:16px;height:16px;"></i>
          </button>
        </div>
        <div class="map-popup-body">
          <div class="map-place-cat">${esc(place.categoryLabel)}</div>
          <h2 class="heading-card" style="margin-top:3px;font-size:1.22rem;">${esc(place.name)}</h2>
          <p class="map-popup-summary">${esc(place.summary || place.subtitle)}</p>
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

    refreshIcons(host);
    host.querySelector('#popup-close-btn')?.addEventListener('click', () => {
      selectPlace(null, false);
    });
  }

  function selectPlace(id, focusMap = true) {
    state.selectedId = id;
    const filtered = getFiltered();
    renderMarkers(filtered);
    renderPopup();

    if (id && focusMap && map) {
      const place = placesRepo.findById(id);
      if (place) {
        map.flyTo([place.lat, place.lng], Math.max(map.getZoom(), 16), {
          duration: 0.45,
        });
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
      if (!siteHeader || !searchWrap) return;
      const isFocused =
        searchWrap.contains(document.activeElement) ||
        Boolean(categoryBar?.contains(document.activeElement)) ||
        Boolean(suggestionsBox?.contains(document.activeElement));
      const hasVal = Boolean(state.query.trim());
      const isExpanded = isFocused || hasVal;
      const showSuggestions = !isSearchEntering && isFocused && hasVal;
      const showCategories = !isSearchEntering && isExpanded && !showSuggestions;
      const showActiveCatPill = !isSearchEntering && !isExpanded && Boolean(state.category);
      siteHeader.classList.toggle('is-search-detached', isSearchEntering || isExpanded);
      categoryBar?.classList.toggle('is-open', showCategories);
      suggestionsBox?.classList.toggle('is-open', showSuggestions);
      activeCatPill?.classList.toggle('is-visible', showActiveCatPill);
      pumpUnifiedGlass(450);
    };

    syncHeaderNotch();
    window.addEventListener('resize', updateUnifiedGlassPath);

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
    if (!isSearchEntering) return;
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
    revealFrame1 = requestAnimationFrame(() => {
      revealSearchBar();
    });
  };

  if (isSearchEntering) {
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
  }

  const unsubPlaces = placesRepo.subscribe(() => syncAll());
  const unsubRoute = routeStore.subscribe(() => {
    const filtered = getFiltered();
    renderMarkers(filtered);
    renderPopup();
  });
  const unsubTheme = themeStore.subscribe(() => {
    renderMarkers(getFiltered());
  });

  return () => {
    if (glassRaf) cancelAnimationFrame(glassRaf);
    if (updateUnifiedGlassPathFn) window.removeEventListener('resize', updateUnifiedGlassPathFn);
    cancelAnimationFrame(revealFrame1);
    cancelAnimationFrame(revealFrame2);
    clearTimeout(revealTimeout);
    window.removeEventListener('route-transition-end', onRouteTransitionEnd);
    document.getElementById('site-header')?.classList.remove('is-search-detached', 'is-search-hovered');
    unsubPlaces();
    unsubRoute();
    unsubTheme();
    if (map) {
      map.remove();
      map = null;
    }
  };
}
