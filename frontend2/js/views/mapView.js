/**
 * 2. Harita ve Keşif Sayfası Görünümü (Map & Exploration View)
 *
 * Leaflet + MarkerCluster kullanarak tüm gerçek backend duraklarını
 * senkronize liste, arama, kategori/dönem filtreleri ve kompakt bilgi
 * penceresiyle sunar.
 */

import { placesRepo } from '../api.js';
import { routeStore } from '../routeStore.js';
import {
  CANAKKALE_BOUNDS,
  CANAKKALE_CENTER,
  createBaseTileLayer,
  esc,
  refreshIcons,
  renderEmptyState,
  renderErrorState,
  renderLoadingState,
  renderPlaceImage,
} from '../ui.js';

export function mountMapView(container, queryParams) {
  const state = {
    query: queryParams.get('q') || '',
    category: queryParams.get('kategori') || '',
    era: '',
    selectedId: queryParams.get('yer') || null,
    satellite: false,
    mobileSheetOpen: false,
  };

  let map = null;
  let tileLayer = null;
  let clusterGroup = null;
  let markersById = new Map();
  let hasInitialFit = false;
  let onContainerClick = null;
  let onContainerKeydown = null;

  container.innerHTML = `
    <div class="map-workspace">
      <aside id="map-sidebar" class="map-sidebar" aria-label="Durak keşif paneli">
        <div class="map-sidebar-top">
          <div class="map-sidebar-head">
            <h1 class="heading-card" style="font-size:1.38rem;">Çanakkale'yi keşfet</h1>
            <div style="display:flex;align-items:center;gap:8px;">
              <span id="map-count-pill" class="count-pill">0 durak</span>
              <button
                type="button"
                id="close-mobile-sheet"
                class="btn-icon mobile-menu-btn"
                aria-label="Listeyi kapat"
              >
                <i data-lucide="x"></i>
              </button>
            </div>
          </div>

          <div class="search-input-wrap">
            <i data-lucide="search" class="search-icon"></i>
            <label for="map-search-input" class="sr-only">Duraklarda ara</label>
            <input
              id="map-search-input"
              class="input-field has-icon"
              type="search"
              value="${esc(state.query)}"
              placeholder="Durak, bölge veya açıklama ara..."
            >
          </div>

          <div id="map-category-chips" class="map-filter-scroll" aria-label="Kategori filtreleri"></div>
          <div id="map-era-chips" class="map-filter-scroll" aria-label="Dönem filtreleri"></div>
          <div id="map-clear-filters-wrap" style="margin-top:8px;text-align:right;display:none;">
            <button type="button" id="map-clear-filters" class="inline-action">
              <i data-lucide="filter-x"></i>
              <span>Filtreleri temizle</span>
            </button>
          </div>
        </div>

        <div id="map-places-list" class="map-list"></div>

        <div id="map-sidebar-footer" class="map-sidebar-footer"></div>
      </aside>

      <div class="map-canvas-wrap">
        <div id="explore-map" class="map-street-tone" role="application" aria-label="Çanakkale etkileşimli turizm haritası"></div>

        <!-- Mobil üst arama & filtre -->
        <div class="mobile-map-top">
          <div class="search-input-wrap">
            <i data-lucide="search" class="search-icon"></i>
            <label for="mobile-map-search" class="sr-only">Durak ara</label>
            <input
              id="mobile-map-search"
              class="input-field has-icon"
              type="search"
              value="${esc(state.query)}"
              placeholder="Çanakkale duraklarında ara..."
            >
          </div>
          <div id="mobile-category-chips" class="map-filter-scroll"></div>
        </div>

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

        <!-- Mobil alt kontrol çubuğu -->
        <div class="mobile-map-bottom-bar">
          <button type="button" id="open-mobile-sheet" class="btn btn-secondary">
            <i data-lucide="list"></i>
            <span id="mobile-list-btn-label">Durak Listesi</span>
          </button>
          <a id="mobile-route-btn" class="btn btn-primary" href="#/rota-olustur">
            <i data-lucide="route"></i>
            <span id="mobile-route-btn-label">Rota</span>
          </a>
        </div>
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
      maxZoom: 18,
      maxBounds: CANAKKALE_BOUNDS,
      maxBoundsViscosity: 0.7,
      zoomControl: false,
    });

    tileLayer = createBaseTileLayer(false).addTo(map);

    if (typeof L.markerClusterGroup === 'function') {
      clusterGroup = L.markerClusterGroup({
        maxClusterRadius: 52,
        spiderfyOnMaxZoom: true,
        showCoverageOnHover: false,
        iconCreateFunction(cluster) {
          const count = cluster.getChildCount();
          return L.divIcon({
            html: `<div class="atlas-cluster-pin">${count}</div>`,
            className: '',
            iconSize: [40, 40],
            iconAnchor: [20, 20],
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
      era: state.era,
    });
  }

  function syncAll() {
    renderFilters();
    const filtered = getFiltered();
    renderList(filtered);
    renderMarkers(filtered);
    renderPopup();
    renderRouteFooter();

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

  function renderFilters() {
    const categories = placesRepo.getAvailableCategories();
    const eras = placesRepo.getAvailableEras();
    const catHtml = categories.length
      ? `
        <button type="button" class="chip ${!state.category ? 'is-active' : ''}" data-cat="">
          Tümü
        </button>
        ${categories
          .map(
            (c) => `
              <button type="button" class="chip ${state.category === c.key ? 'is-active' : ''}" data-cat="${esc(c.key)}">
                ${esc(c.label)}
              </button>
            `
          )
          .join('')}
      `
      : '';

    const catDesktop = container.querySelector('#map-category-chips');
    const catMobile = container.querySelector('#mobile-category-chips');
    if (catDesktop) catDesktop.innerHTML = catHtml;
    if (catMobile) catMobile.innerHTML = catHtml;

    const eraBox = container.querySelector('#map-era-chips');
    if (eraBox) {
      eraBox.innerHTML =
        eras.length > 1
          ? eras
              .map(
                (e) => `
                  <button type="button" class="chip ${state.era === e.key ? 'is-active' : ''}" data-era="${esc(e.key)}">
                    ${esc(e.label)}
                  </button>
                `
              )
              .join('')
          : '';
    }

    const hasFilters = Boolean(state.query.trim() || state.category || state.era);
    const clearWrap = container.querySelector('#map-clear-filters-wrap');
    if (clearWrap) clearWrap.style.display = hasFilters ? 'block' : 'none';
  }

  function renderList(filtered) {
    const listEl = container.querySelector('#map-places-list');
    const countPill = container.querySelector('#map-count-pill');
    const mobileBtnLabel = container.querySelector('#mobile-list-btn-label');

    if (countPill) countPill.textContent = `${filtered.length} durak`;
    if (mobileBtnLabel) mobileBtnLabel.textContent = `Durak Listesi (${filtered.length})`;
    if (!listEl) return;

    if (placesRepo.loading && placesRepo.places.length === 0) {
      listEl.innerHTML = renderLoadingState('Duraklar yükleniyor...', true);
      return;
    }
    if (placesRepo.error && placesRepo.places.length === 0) {
      listEl.innerHTML = renderErrorState(placesRepo.error, true);
      refreshIcons(listEl);
      return;
    }
    if (filtered.length === 0) {
      listEl.innerHTML = renderEmptyState({
        compact: true,
        icon: 'search-x',
        title: 'Durak bulunamadı',
        subtitle: 'Arama veya kategori filtrelerine uyan bir durak bulunamadı.',
        actionHtml: `<button type="button" class="btn btn-secondary btn-sm" data-clear-all>Filtreleri Temizle</button>`,
      });
      refreshIcons(listEl);
      return;
    }

    listEl.innerHTML = filtered
      .map((place) => {
        const isSelected = state.selectedId === place.id;
        const routeIdx = routeStore.indexOf(place.id);
        const inRoute = routeIdx >= 0;
        const photo = place.photos[0] || null;

        return `
          <div
            class="map-place-item ${isSelected ? 'is-selected' : ''}"
            data-select-place="${esc(place.id)}"
            tabindex="0"
            role="button"
            aria-label="${esc(place.name)} durağını haritada göster"
          >
            <div class="map-place-thumb">
              ${renderPlaceImage(photo, place.name)}
              ${inRoute ? `<span class="thumb-route-badge">${routeIdx + 1}</span>` : ''}
            </div>
            <div class="map-place-info">
              <div class="map-place-cat">${esc(place.categoryLabel)}</div>
              <div class="map-place-name">${esc(place.name)}</div>
              ${place.address ? `<div class="map-place-addr">${esc(place.address)}</div>` : ''}
              <div class="map-place-actions">
                <a class="inline-action" href="#/durak/${encodeURIComponent(place.id)}" data-stop-prop>
                  <span>Detay</span>
                  <i data-lucide="arrow-right"></i>
                </a>
                <button
                  type="button"
                  class="inline-action ${inRoute ? 'is-route' : ''}"
                  data-toggle-route="${esc(place.id)}"
                  data-stop-prop
                >
                  <i data-lucide="${inRoute ? 'check' : 'plus'}"></i>
                  <span>${inRoute ? 'Rotada' : 'Rotaya Ekle'}</span>
                </button>
              </div>
            </div>
          </div>
        `;
      })
      .join('');

    refreshIcons(listEl);
  }

  function renderMarkers(filtered) {
    if (!map || !clusterGroup) return;
    clusterGroup.clearLayers();
    markersById.clear();

    for (const place of filtered) {
      const routeIdx = routeStore.indexOf(place.id);
      const inRoute = routeIdx >= 0;
      const isSelected = state.selectedId === place.id;
      const label = inRoute ? String(routeIdx + 1) : String(place.stopNumber || '•');

      const icon = L.divIcon({
        html: `<div class="atlas-marker-pin ${inRoute ? 'is-in-route' : ''} ${isSelected ? 'is-selected' : ''}">${esc(label)}</div>`,
        className: '',
        iconSize: [34, 34],
        iconAnchor: [17, 17],
      });

      const marker = L.marker([place.lat, place.lng], { icon });
      marker.bindTooltip(esc(place.name), {
        direction: 'top',
        offset: [0, -18],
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

  function renderRouteFooter() {
    const footer = container.querySelector('#map-sidebar-footer');
    const mobileRouteBtn = container.querySelector('#mobile-route-btn');
    const mobileRouteLabel = container.querySelector('#mobile-route-btn-label');
    const count = routeStore.count;

    if (footer) {
      footer.innerHTML = `
        <div style="display:flex;align-items:center;gap:8px;font-size:0.86rem;font-weight:600;color:var(--brand-primary);">
          <i data-lucide="route" style="width:17px;height:17px;color:var(--accent);"></i>
          <span>${count > 0 ? `Rotanda ${count} durak var` : 'Kendi gezi rotanı oluştur'}</span>
        </div>
        <a class="btn btn-sm ${count > 0 ? 'btn-accent' : 'btn-primary'}" href="#/rota-olustur">
          ${count > 0 ? 'Rotayı Düzenle' : 'Rota Oluştur'}
        </a>
      `;
      refreshIcons(footer);
    }

    if (mobileRouteBtn && mobileRouteLabel) {
      mobileRouteBtn.className = `btn ${count > 0 ? 'btn-accent' : 'btn-primary'}`;
      mobileRouteLabel.textContent = count > 0 ? `Rota (${count})` : 'Rota';
    }
  }

  function selectPlace(id, focusMap = true) {
    state.selectedId = id;
    const filtered = getFiltered();
    renderList(filtered);
    renderMarkers(filtered);
    renderPopup();

    if (id && focusMap && map) {
      const place = placesRepo.findById(id);
      if (place) {
        map.flyTo([place.lat, place.lng], Math.max(map.getZoom(), 16), {
          duration: 0.45,
        });
      }
      // Seçili durak listede görünür alana kaydırılır
      const card = container.querySelector(`[data-select-place="${CSS.escape(id)}"]`);
      card?.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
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

  function clearFilters() {
    state.query = '';
    state.category = '';
    state.era = '';
    const dInput = container.querySelector('#map-search-input');
    const mInput = container.querySelector('#mobile-map-search');
    if (dInput) dInput.value = '';
    if (mInput) mInput.value = '';
    syncAll();
  }

  function setMobileSheet(open) {
    state.mobileSheetOpen = open;
    const sidebar = container.querySelector('#map-sidebar');
    if (sidebar) sidebar.classList.toggle('is-sheet-open', open);
  }

  function bindStaticEvents() {
    const syncSearch = (val) => {
      state.query = val;
      const dInput = container.querySelector('#map-search-input');
      const mInput = container.querySelector('#mobile-map-search');
      if (dInput && dInput.value !== val) dInput.value = val;
      if (mInput && mInput.value !== val) mInput.value = val;
      syncAll();
    };

    container.querySelector('#map-search-input')?.addEventListener('input', (e) => syncSearch(e.target.value));
    container.querySelector('#mobile-map-search')?.addEventListener('input', (e) => syncSearch(e.target.value));

    onContainerClick = (e) => {
      if (e.target.closest('[data-stop-prop]')) return;

      const catBtn = e.target.closest('[data-cat]');
      if (catBtn) {
        const nextCat = catBtn.getAttribute('data-cat');
        state.category = state.category === nextCat ? '' : nextCat;
        syncAll();
        return;
      }

      const eraBtn = e.target.closest('[data-era]');
      if (eraBtn) {
        const nextEra = eraBtn.getAttribute('data-era');
        state.era = state.era === nextEra ? '' : nextEra;
        syncAll();
        return;
      }

      if (e.target.closest('#map-clear-filters') || e.target.closest('[data-clear-all]')) {
        clearFilters();
        return;
      }

      const placeRow = e.target.closest('[data-select-place]');
      if (placeRow) {
        const id = placeRow.getAttribute('data-select-place');
        selectPlace(id, true);
        setMobileSheet(false);
      }
    };

    onContainerKeydown = (e) => {
      if (e.key === 'Enter' || e.key === ' ') {
        const placeRow = e.target.closest('[data-select-place]');
        if (placeRow && !e.target.closest('a, button')) {
          e.preventDefault();
          selectPlace(placeRow.getAttribute('data-select-place'), true);
          setMobileSheet(false);
        }
      }
    };

    container.addEventListener('click', onContainerClick);
    container.addEventListener('keydown', onContainerKeydown);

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
    });

    container.querySelector('#open-mobile-sheet')?.addEventListener('click', () => setMobileSheet(true));
    container.querySelector('#close-mobile-sheet')?.addEventListener('click', () => setMobileSheet(false));
  }

  const unsubPlaces = placesRepo.subscribe(() => syncAll());
  const unsubRoute = routeStore.subscribe(() => {
    const filtered = getFiltered();
    renderList(filtered);
    renderMarkers(filtered);
    renderPopup();
    renderRouteFooter();
  });

  return () => {
    unsubPlaces();
    unsubRoute();
    if (onContainerClick) container.removeEventListener('click', onContainerClick);
    if (onContainerKeydown) container.removeEventListener('keydown', onContainerKeydown);
    if (map) {
      map.remove();
      map = null;
    }
  };
}
