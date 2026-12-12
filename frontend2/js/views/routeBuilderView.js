/**
 * 4. Rota Oluşturma Sayfası Görünümü (Route Builder View)
 *
 * - Sürükle-bırak (HTML5 Drag & Drop) + erişilebilir yukarı/aşağı sıralama butonları
 * - Durak ekleme seçicisi (gerçek backend duraklarından)
 * - Canlı numaralandırılmış Leaflet rota haritası
 * - Yalnızca gerçek OSRM yaya yolu bulunduğunda çizilen rota çizgisi, mesafe ve süre
 * - Tarayıcı localStorage üzerinde kalıcı saklama (şeffaf bilgilendirme ile)
 */

import { placesRepo } from '../api.js';
import { routeStore } from '../routeStore.js';
import {
  fetchWalkingRoute,
  formatRouteDistance,
  formatRouteDuration,
} from '../routing.js';
import { themeStore } from '../themeStore.js';
import {
  CANAKKALE_BOUNDS,
  CANAKKALE_CENTER,
  createBaseTileLayer,
  esc,
  refreshIcons,
  renderEmptyState,
  renderPlaceImage,
  showToast,
} from '../ui.js';

export function mountRouteBuilderView(container) {
  let map = null;
  let routeLayer = null;
  let routePolyline = null;
  let markersLayer = null;
  let walkingResult = null;
  let isRouting = false;
  let routeReqId = 0;
  let pickerOpen = false;
  let pickerQuery = '';
  let dragFromIndex = null;
  let isActive = true;
  let needsSync = false;
  let savedListScrollTop = 0;
  let onContainerClick = null;
  let onWindowKeydown = null;

  function getRouteLineColor() {
    return themeStore.isDark ? '#34D399' : '#0B3D2E';
  }

  container.innerHTML = `
    <div class="route-workspace">
      <section class="route-panel" aria-label="Rota düzenleme paneli">
        <div class="route-panel-head">
          <span class="eyebrow">ROTA PLANLAYICI</span>
          <label for="route-title-input" class="sr-only">Rota başlığı</label>
          <input
            id="route-title-input"
            class="route-title-input"
            type="text"
            maxlength="80"
            value="${esc(routeStore.title)}"
            placeholder="Rotana bir başlık ver..."
          >
          <div id="route-stats-strip" class="route-stats-strip"></div>
          <div class="storage-note">
            <i data-lucide="info"></i>
            <span>Rota listeniz bu tarayıcıda (localStorage) otomatik olarak saklanır.</span>
          </div>
        </div>

        <div id="route-stops-list" class="route-stops-list"></div>

        <div class="route-panel-footer">
          <button type="button" id="open-stop-picker" class="btn btn-secondary">
            <i data-lucide="plus"></i>
            <span>Durak Ekle</span>
          </button>
          <a id="view-route-btn" class="btn btn-primary" href="#/rota">
            <i data-lucide="eye"></i>
            <span>Rotayı Görüntüle</span>
          </a>
        </div>
      </section>

      <div class="map-canvas-wrap">
        <div id="route-builder-map" class="map-street-tone" role="application" aria-label="Rota haritası"></div>
      </div>
    </div>

    <div id="stop-picker-host"></div>
  `;

  refreshIcons(container);
  initMap();
  bindEvents();
  syncAll();

  function initMap() {
    const el = container.querySelector('#route-builder-map');
    if (!el || typeof L === 'undefined') return;

    map = L.map(el, {
      center: CANAKKALE_CENTER,
      zoom: 14,
      minZoom: 10,
      maxZoom: 18,
      maxBounds: CANAKKALE_BOUNDS,
      maxBoundsViscosity: 0.7,
    });
    createBaseTileLayer(false).addTo(map);
    routeLayer = L.layerGroup().addTo(map);
    markersLayer = L.layerGroup().addTo(map);
  }

  function getStops() {
    return routeStore.resolveStops(placesRepo.places);
  }

  function syncAll() {
    const stops = getStops();
    renderStats(stops);
    renderStopsList(stops);
    renderMapMarkers(stops);
    updateWalkingRoute(stops);
    if (pickerOpen) renderPickerResults();
  }

  function renderStats(stops) {
    const strip = container.querySelector('#route-stats-strip');
    const viewBtn = container.querySelector('#view-route-btn');
    if (viewBtn) {
      viewBtn.style.opacity = stops.length === 0 ? '0.55' : '1';
      viewBtn.style.pointerEvents = stops.length === 0 ? 'none' : 'auto';
    }
    if (!strip) return;

    const parts = [
      `<span class="route-stat-item"><i data-lucide="map-pin"></i><strong>${stops.length}</strong> durak</span>`,
    ];

    if (stops.length > 0) {
      parts.push(
        `<span class="route-stat-item"><i data-lucide="flag"></i>Başlangıç: <strong>${esc(stops[0].name)}</strong></span>`
      );
    }

    if (isRouting) {
      parts.push(`<span class="route-stat-item">Yürüyüş yolu hesaplanıyor...</span>`);
    } else if (walkingResult?.isStreetSnapped) {
      const dist = formatRouteDistance(walkingResult.distanceMeters);
      const dur = formatRouteDuration(walkingResult.durationSeconds);
      if (dist) {
        parts.push(`<span class="route-stat-item"><i data-lucide="footprints"></i><strong>${esc(dist)}</strong></span>`);
      }
      if (dur) {
        parts.push(`<span class="route-stat-item"><i data-lucide="clock"></i>~<strong>${esc(dur)}</strong></span>`);
      }
    }

    strip.innerHTML = parts.join('');
    refreshIcons(strip);
  }

  function renderStopsList(stops) {
    const listEl = container.querySelector('#route-stops-list');
    if (!listEl) return;

    if (stops.length === 0) {
      listEl.innerHTML = renderEmptyState({
        compact: true,
        icon: 'route',
        title: 'Rotanız henüz boş',
        subtitle:
          'Aşağıdaki "Durak Ekle" butonunu kullanarak veya haritadan beğendiğiniz yerleri ekleyerek gezi planınızı oluşturun.',
        actionHtml: `<a class="btn btn-secondary btn-sm" href="#/harita">Haritayı Keşfet</a>`,
      });
      refreshIcons(listEl);
      return;
    }

    listEl.innerHTML = `
      ${stops
        .map((stop, idx) => {
          const photo = stop.photos[0] || null;
          return `
            <div
              class="route-stop-card"
              draggable="true"
              data-stop-index="${idx}"
              data-stop-id="${esc(stop.id)}"
            >
              <span class="drag-handle" title="Sıralamak için sürükleyin" aria-hidden="true">
                <i data-lucide="grip-vertical" style="width:16px;height:16px;"></i>
              </span>
              <span class="route-stop-num">${idx + 1}</span>
              <div class="route-stop-thumb" style="overflow:hidden;">
                ${renderPlaceImage(photo, stop.name)}
              </div>
              <div class="route-stop-info">
                <a class="route-stop-name" href="#/durak/${encodeURIComponent(stop.id)}">${esc(stop.name)}</a>
                <div class="route-stop-sub">${esc(stop.categoryLabel)}${stop.address ? ` · ${esc(stop.address)}` : ''}</div>
              </div>
              <div class="route-stop-controls">
                <button
                  type="button"
                  class="btn-icon"
                  data-move-up="${idx}"
                  ${idx === 0 ? 'disabled' : ''}
                  aria-label="${esc(stop.name)} durağını yukarı taşı"
                  title="Yukarı taşı"
                >
                  <i data-lucide="chevron-up"></i>
                </button>
                <button
                  type="button"
                  class="btn-icon"
                  data-move-down="${idx}"
                  ${idx === stops.length - 1 ? 'disabled' : ''}
                  aria-label="${esc(stop.name)} durağını aşağı taşı"
                  title="Aşağı taşı"
                >
                  <i data-lucide="chevron-down"></i>
                </button>
                <button
                  type="button"
                  class="btn-icon"
                  data-remove-stop="${esc(stop.id)}"
                  aria-label="${esc(stop.name)} durağını rotadan çıkar"
                  title="Rotadan çıkar"
                >
                  <i data-lucide="trash-2"></i>
                </button>
              </div>
            </div>
          `;
        })
        .join('')}
      <div style="padding-top:6px;text-align:right;">
        <button type="button" id="clear-route-btn" class="inline-action" style="color:var(--text-secondary);">
          <i data-lucide="x"></i>
          <span>Tüm durakları temizle</span>
        </button>
      </div>
    `;

    refreshIcons(listEl);
    bindDragAndDrop(listEl);
  }

  function bindDragAndDrop(listEl) {
    const cards = listEl.querySelectorAll('.route-stop-card');
    cards.forEach((card) => {
      card.addEventListener('dragstart', (e) => {
        dragFromIndex = Number(card.getAttribute('data-stop-index'));
        card.classList.add('is-dragging');
        e.dataTransfer.effectAllowed = 'move';
      });

      card.addEventListener('dragend', () => {
        card.classList.remove('is-dragging');
        cards.forEach((c) => c.classList.remove('drag-over'));
        dragFromIndex = null;
      });

      card.addEventListener('dragover', (e) => {
        e.preventDefault();
        e.dataTransfer.dropEffect = 'move';
        card.classList.add('drag-over');
      });

      card.addEventListener('dragleave', () => {
        card.classList.remove('drag-over');
      });

      card.addEventListener('drop', (e) => {
        e.preventDefault();
        card.classList.remove('drag-over');
        const toIndex = Number(card.getAttribute('data-stop-index'));
        if (dragFromIndex !== null && dragFromIndex !== toIndex) {
          routeStore.reorder(dragFromIndex, toIndex);
        }
      });
    });
  }

  function renderMapMarkers(stops) {
    if (!map || !markersLayer) return;
    markersLayer.clearLayers();

    stops.forEach((stop, idx) => {
      const icon = L.divIcon({
        html: `<div class="atlas-marker-pin is-in-route">${idx + 1}</div>`,
        className: '',
        iconSize: [34, 34],
        iconAnchor: [17, 17],
      });
      const marker = L.marker([stop.lat, stop.lng], { icon });
      marker.bindTooltip(`${idx + 1}. ${esc(stop.name)}`, {
        direction: 'top',
        offset: [0, -18],
        className: 'atlas-tooltip',
      });
      markersLayer.addLayer(marker);
    });

    if (stops.length === 1) {
      map.setView([stops[0].lat, stops[0].lng], 15.5, { animate: true });
    } else if (stops.length > 1) {
      const bounds = L.latLngBounds(stops.map((s) => [s.lat, s.lng]));
      map.fitBounds(bounds, { padding: [52, 52], maxZoom: 16 });
    }
  }

  async function updateWalkingRoute(stops) {
    if (routeLayer) routeLayer.clearLayers();
    routePolyline = null;
    const seq = ++routeReqId;

    if (stops.length < 2) {
      walkingResult = null;
      isRouting = false;
      renderStats(stops);
      return;
    }

    isRouting = true;
    walkingResult = null;
    renderStats(stops);

    const result = await fetchWalkingRoute(stops);
    if (seq !== routeReqId || !map) return;

    isRouting = false;
    walkingResult = result;
    renderStats(stops);

    // Yalnızca gerçek sokak/yaya geometrisi döndüğünde rota çizgisi çizilir.
    if (result.isStreetSnapped && routeLayer && result.latLngs.length >= 2) {
      routePolyline = L.polyline(result.latLngs, {
        color: getRouteLineColor(),
        weight: 4,
        opacity: 0.9,
        lineCap: 'round',
        lineJoin: 'round',
      }).addTo(routeLayer);
    }
  }

  function renderPickerResults() {
    const body = container.querySelector('#picker-modal-body');
    if (!body) return;

    const candidates = placesRepo.filter({ query: pickerQuery });
    body.innerHTML =
      candidates.length === 0
        ? `<p class="text-muted" style="text-align:center;padding:24px 0;">Eşleşen durak bulunamadı.</p>`
        : candidates
            .map((p) => {
              const inRoute = routeStore.contains(p.id);
              const photo = p.photos[0] || null;
              return `
                <div class="route-stop-card" style="background:var(--bg-surface);">
                  <div class="route-stop-thumb" style="overflow:hidden;">
                    ${renderPlaceImage(photo, p.name)}
                  </div>
                  <div class="route-stop-info">
                    <div class="route-stop-name">${esc(p.name)}</div>
                    <div class="route-stop-sub">${esc(p.categoryLabel)}</div>
                  </div>
                  <button
                    type="button"
                    class="btn btn-sm ${inRoute ? 'btn-route-active' : 'btn-primary'}"
                    data-picker-toggle="${esc(p.id)}"
                  >
                    <i data-lucide="${inRoute ? 'check' : 'plus'}"></i>
                    <span>${inRoute ? 'Eklendi' : 'Ekle'}</span>
                  </button>
                </div>
              `;
            })
            .join('');

    refreshIcons(body);
    body.querySelectorAll('[data-picker-toggle]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const id = btn.getAttribute('data-picker-toggle');
        const place = placesRepo.findById(id);
        const added = routeStore.toggle(id);
        if (place) {
          showToast(
            added ? `${place.name} rotanıza eklendi.` : `${place.name} rotanızdan çıkarıldı.`
          );
        }
      });
    });
  }

  function renderPickerModal() {
    const host = container.querySelector('#stop-picker-host');
    if (!host) return;
    if (!pickerOpen) {
      host.innerHTML = '';
      return;
    }

    host.innerHTML = `
      <div class="modal-backdrop" id="picker-backdrop" role="dialog" aria-modal="true" aria-label="Rotaya durak ekle">
        <div class="modal-card">
          <div class="modal-head">
            <h2 class="heading-card" style="font-size:1.25rem;">Rotaya Durak Ekle</h2>
            <button type="button" id="close-stop-picker" class="btn-icon" aria-label="Kapat">
              <i data-lucide="x"></i>
            </button>
          </div>
          <div style="padding:12px 20px;border-bottom:1px solid var(--border);">
            <div class="search-input-wrap">
              <i data-lucide="search" class="search-icon"></i>
              <input
                id="picker-search-input"
                class="input-field has-icon"
                type="search"
                value="${esc(pickerQuery)}"
                placeholder="Durak adı veya kategori ara..."
              >
            </div>
          </div>
          <div class="modal-body" id="picker-modal-body"></div>
        </div>
      </div>
    `;

    refreshIcons(host);
    renderPickerResults();

    const searchInput = host.querySelector('#picker-search-input');
    searchInput?.addEventListener('input', (e) => {
      pickerQuery = e.target.value;
      renderPickerResults();
    });

    host.querySelector('#close-stop-picker')?.addEventListener('click', () => {
      pickerOpen = false;
      renderPickerModal();
    });
    host.querySelector('#picker-backdrop')?.addEventListener('click', (e) => {
      if (e.target.id === 'picker-backdrop') {
        pickerOpen = false;
        renderPickerModal();
      }
    });
  }

  function bindEvents() {
    container.querySelector('#route-title-input')?.addEventListener('input', (e) => {
      routeStore.setTitle(e.target.value);
    });

    container.querySelector('#open-stop-picker')?.addEventListener('click', () => {
      pickerOpen = true;
      pickerQuery = '';
      renderPickerModal();
    });

    onContainerClick = (e) => {
      const upBtn = e.target.closest('[data-move-up]');
      if (upBtn) {
        routeStore.moveUp(Number(upBtn.getAttribute('data-move-up')));
        return;
      }

      const downBtn = e.target.closest('[data-move-down]');
      if (downBtn) {
        routeStore.moveDown(Number(downBtn.getAttribute('data-move-down')));
        return;
      }

      const removeBtn = e.target.closest('[data-remove-stop]');
      if (removeBtn) {
        const id = removeBtn.getAttribute('data-remove-stop');
        const place = placesRepo.findById(id);
        routeStore.remove(id);
        if (place) showToast(`${place.name} rotanızdan çıkarıldı.`);
        return;
      }

      if (e.target.closest('#clear-route-btn')) {
        routeStore.clear();
        showToast('Rota listeniz temizlendi.');
      }
    };

    onWindowKeydown = (e) => {
      if (!isActive) return;
      if (e.key === 'Escape' && pickerOpen) {
        pickerOpen = false;
        renderPickerModal();
      }
    };

    container.addEventListener('click', onContainerClick);
    window.addEventListener('keydown', onWindowKeydown);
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
      syncAll();
    } else {
      needsSync = true;
    }
  });
  const unsubTheme = themeStore.subscribe(() => {
    routePolyline?.setStyle({ color: getRouteLineColor() });
  });

  return {
    onActivate() {
      isActive = true;
      const titleInput = container.querySelector('#route-title-input');
      if (titleInput && titleInput.value !== routeStore.title) {
        titleInput.value = routeStore.title;
      }
      if (needsSync) {
        needsSync = false;
        syncAll();
      }
      const listEl = container.querySelector('#route-stops-list');
      if (listEl) {
        listEl.scrollTop = savedListScrollTop;
      }
      if (map) {
        map.invalidateSize({ animate: false });
        requestAnimationFrame(() => {
          if (isActive) map?.invalidateSize({ animate: false });
        });
      }
    },
    onDeactivate() {
      isActive = false;
      const listEl = container.querySelector('#route-stops-list');
      if (listEl) {
        savedListScrollTop = listEl.scrollTop;
      }
    },
    destroy() {
      isActive = false;
      unsubPlaces();
      unsubRoute();
      unsubTheme();
      if (onContainerClick) container.removeEventListener('click', onContainerClick);
      if (onWindowKeydown) window.removeEventListener('keydown', onWindowKeydown);
      routeReqId++;
      if (map) {
        map.remove();
        map = null;
        routeLayer = null;
        routePolyline = null;
        markersLayer = null;
      }
    },
  };
}
