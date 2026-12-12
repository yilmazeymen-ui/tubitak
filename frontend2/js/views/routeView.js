/**
 * 5. Rota Görüntüleme Sayfası Görünümü (Route Viewer View)
 *
 * Oluşturulan rotayı sıralı editoryal gezi planı ve etkileşimli harita
 * eşliğinde sunar. Her durak kendi detay sayfasına bağlanır.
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
  renderLoadingState,
  renderPlaceImage,
} from '../ui.js';

export function mountRouteView(container) {
  let map = null;
  let routeLayer = null;
  let routePolyline = null;
  let markersLayer = null;
  let routeReqId = 0;
  let isActive = true;
  let needsRender = false;

  function getRouteLineColor() {
    return themeStore.isDark ? '#34D399' : '#0B3D2E';
  }

  function cleanupMap() {
    routeReqId++;
    if (map) {
      map.remove();
      map = null;
      routeLayer = null;
      routePolyline = null;
      markersLayer = null;
    }
  }

  function render() {
    cleanupMap();

    if (placesRepo.loading && placesRepo.places.length === 0) {
      container.innerHTML = `<div class="container route-view-page">${renderLoadingState()}</div>`;
      return;
    }

    const stops = routeStore.resolveStops(placesRepo.places);

    if (stops.length === 0) {
      container.innerHTML = `
        <div class="container route-view-page">
          ${renderEmptyState({
            icon: 'route',
            title: 'Henüz oluşturulmuş bir rotanız yok',
            subtitle:
              'Çanakkale duraklarını keşfedip rotanıza ekleyerek kişisel gezi planınızı burada görüntüleyebilirsiniz.',
            actionHtml: `
              <div style="display:flex;gap:10px;justify-content:center;flex-wrap:wrap;">
                <a class="btn btn-primary" href="#/rota-olustur">Rota Oluştur</a>
                <a class="btn btn-secondary" href="#/harita">Haritayı Keşfet</a>
              </div>
            `,
          })}
        </div>
      `;
      refreshIcons(container);
      return;
    }

    container.innerHTML = `
      <div class="container route-view-page">
        <div class="route-view-header">
          <div>
            <span class="eyebrow">GEZİ PLANIM</span>
            <h1 class="heading-display" style="font-size:clamp(1.9rem,3vw,2.6rem);margin-top:8px;">
              ${esc(routeStore.title)}
            </h1>
            <div id="route-view-stats" class="route-stats-strip" style="margin-top:10px;">
              <span class="route-stat-item"><i data-lucide="map-pin"></i><strong>${stops.length}</strong> durak</span>
              <span class="route-stat-item"><i data-lucide="flag"></i>Başlangıç: <strong>${esc(stops[0].name)}</strong></span>
            </div>
          </div>

          <div style="display:flex;gap:10px;flex-wrap:wrap;">
            <a class="btn btn-primary" href="#/rota-olustur">
              <i data-lucide="pencil"></i>
              <span>Rotayı Düzenle</span>
            </a>
            <a class="btn btn-secondary" href="#/harita">
              <i data-lucide="map"></i>
              <span>Haritayı Keşfet</span>
            </a>
          </div>
        </div>

        <div class="route-view-grid">
          <!-- Sıralı Durak Listesi -->
          <div class="itinerary-list">
            ${stops
              .map((stop, idx) => {
                const photo = stop.photos[0] || null;
                return `
                  <article class="itinerary-stop">
                    <div class="route-stop-num" style="margin-top:2px;">${idx + 1}</div>
                    <a
                      class="itinerary-stop-thumb"
                      href="#/durak/${encodeURIComponent(stop.id)}"
                    >
                      ${renderPlaceImage(photo, stop.name)}
                    </a>
                    <div style="flex:1;min-width:0;">
                      <div class="map-place-cat">${esc(stop.categoryLabel)}</div>
                      <h2 class="heading-card" style="font-size:1.2rem;margin-top:2px;">
                        <a href="#/durak/${encodeURIComponent(stop.id)}">${esc(stop.name)}</a>
                      </h2>
                      <p style="margin:6px 0 8px;font-size:0.86rem;color:var(--text-secondary);line-height:1.5;">
                        ${esc(stop.summary || stop.subtitle)}
                      </p>
                      <div style="display:flex;align-items:center;justify-content:space-between;gap:10px;flex-wrap:wrap;">
                        ${
                          stop.address
                            ? `<span style="font-size:0.78rem;color:var(--text-secondary);">${esc(stop.address)}</span>`
                            : '<span></span>'
                        }
                        <a class="text-link" href="#/durak/${encodeURIComponent(stop.id)}" style="font-size:0.82rem;">
                          <span>Detayları Gör</span>
                          <i data-lucide="arrow-right"></i>
                        </a>
                      </div>
                    </div>
                  </article>
                `;
              })
              .join('')}
          </div>

          <!-- Rota Haritası -->
          <aside class="itinerary-map-card">
            <div class="itinerary-map-box">
              <div id="route-view-map" class="map-street-tone" role="application" aria-label="Rota haritası"></div>
            </div>
            <div id="route-view-map-note" class="itinerary-map-note">
              Seçili duraklar numaralandırılmış sırayla gösterilir. Bu rota tarayıcınızda saklanmaktadır.
            </div>
          </aside>
        </div>
      </div>
    `;

    refreshIcons(container);
    initRouteMap(stops);
  }

  async function initRouteMap(stops) {
    const el = container.querySelector('#route-view-map');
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
      marker.on('click', () => {
        window.location.hash = `#/durak/${encodeURIComponent(stop.id)}`;
      });
      markersLayer.addLayer(marker);
    });

    if (stops.length === 1) {
      map.setView([stops[0].lat, stops[0].lng], 16);
      return;
    }

    const bounds = L.latLngBounds(stops.map((s) => [s.lat, s.lng]));
    map.fitBounds(bounds, { padding: [48, 48], maxZoom: 16 });

    const seq = ++routeReqId;
    const result = await fetchWalkingRoute(stops);
    if (seq !== routeReqId || !map) return;

    if (result.isStreetSnapped && result.latLngs.length >= 2) {
      routePolyline = L.polyline(result.latLngs, {
        color: getRouteLineColor(),
        weight: 4,
        opacity: 0.9,
        lineCap: 'round',
        lineJoin: 'round',
      }).addTo(routeLayer);

      const statsEl = container.querySelector('#route-view-stats');
      const dist = formatRouteDistance(result.distanceMeters);
      const dur = formatRouteDuration(result.durationSeconds);
      if (statsEl && (dist || dur)) {
        statsEl.innerHTML += `
          ${dist ? `<span class="route-stat-item"><i data-lucide="footprints"></i>Toplam yürüyüş: <strong>${esc(dist)}</strong></span>` : ''}
          ${dur ? `<span class="route-stat-item"><i data-lucide="clock"></i>Tahmini süre: <strong>~${esc(dur)}</strong></span>` : ''}
        `;
        refreshIcons(statsEl);
      }

      const noteEl = container.querySelector('#route-view-map-note');
      if (noteEl) {
        noteEl.textContent =
          'Yürüyüş rotası gerçek yaya yolları üzerinden hesaplanmıştır. Rota tarayıcınızda saklanır.';
      }
    }
  }

  render();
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
  const unsubTheme = themeStore.subscribe(() => {
    routePolyline?.setStyle({ color: getRouteLineColor() });
  });

  return {
    onActivate() {
      isActive = true;
      if (needsRender) {
        needsRender = false;
        render();
      } else if (map) {
        map.invalidateSize({ animate: false });
        requestAnimationFrame(() => {
          if (isActive) map?.invalidateSize({ animate: false });
        });
      }
    },
    onDeactivate() {
      isActive = false;
    },
    destroy() {
      isActive = false;
      unsubPlaces();
      unsubRoute();
      unsubTheme();
      cleanupMap();
    },
  };
}
