/**
 * Adım Adım Çanakkale — Ana Uygulama & İstemci Yönlendiricisi
 *
 * Desteklenen rotalar:
 * - #/                  -> Ana Sayfa (Sinematik Hero + Vitrin + 3 Deneyim)
 * - #/harita            -> Harita ve Keşif (?q=..., &kategori=..., &yer=...)
 * - #/cevremi-kesfet    -> Çevremi Keşfet (Konuma göre yakındaki duraklar)
 * - #/durak/:id         -> Durak Detay Sayfası
 * - #/rota-olustur      -> Rota Oluşturma
 * - #/rota              -> Rota Görüntüleme
 */

import { placesRepo } from './api.js';
import { initDevPalette } from './devPalette.js';
import { routeStore } from './routeStore.js';
import { themeStore } from './themeStore.js';
import { brandLogoImg, initImageFallbackHandler, refreshIcons, showToast } from './ui.js';
import { mountDetailView } from './views/detailView.js?v=45';
import { mountDevView } from './views/devView.js?v=44';
import { mountHomeView } from './views/homeView.js?v=44';
import { mountMapView } from './views/mapView.js?v=60';
import { mountNearbyView } from './views/nearbyView.js?v=44';
import { mountRouteBuilderView } from './views/routeBuilderView.js?v=44';
import { mountRouteView } from './views/routeView.js?v=44';

const viewCache = new Map();
const MAX_CACHED_DETAILS = 8;
let activeCacheKey = null;
let currentSection = 'home';
let currentPath = null;
let hasMountedOnce = false;
let activeRouteTransition = null;
let routeTransitionToken = 0;
let fallbackAnimTimer = null;

const SECTION_ORDER = {
  home: 0,
  map: 1,
  nearby: 2,
  'route-builder': 3,
  'route-view': 4,
  dev: 5,
  detail: 6,
};

function prefersReducedMotion() {
  return (
    typeof window !== 'undefined' &&
    window.matchMedia &&
    window.matchMedia('(prefers-reduced-motion: reduce)').matches
  );
}

function resolveSection(normalizedPath) {
  if (normalizedPath === '/harita' || normalizedPath === '/map') return 'map';
  if (normalizedPath === '/cevremi-kesfet' || normalizedPath === '/yakin') return 'nearby';
  if (normalizedPath.startsWith('/durak/')) return 'detail';
  if (normalizedPath === '/dev' || normalizedPath === '/gelistirici') return 'dev';
  if (normalizedPath === '/rota-olustur') return 'route-builder';
  if (normalizedPath === '/rota') return 'route-view';
  return 'home';
}

function getTransitionDirection(prevSection, nextSection, prevPath, nextPath) {
  if (!hasMountedOnce) return null;
  if (prevSection === nextSection) {
    if (nextSection === 'detail' && prevPath !== nextPath) return 'forward';
    return null;
  }
  const prevIdx = SECTION_ORDER[prevSection] ?? 0;
  const nextIdx = SECTION_ORDER[nextSection] ?? 0;
  return nextIdx > prevIdx ? 'forward' : 'backward';
}

function clearRouteTransitionClasses() {
  document.documentElement.classList.remove(
    'route-vt-active',
    'route-vt-forward',
    'route-vt-backward',
    'route-vt-leaving-map'
  );
}

function playFallbackSlide(main, direction) {
  clearTimeout(fallbackAnimTimer);
  main.classList.remove('route-enter-forward', 'route-enter-backward');
  void main.offsetWidth;
  main.classList.add(direction === 'forward' ? 'route-enter-forward' : 'route-enter-backward');
  fallbackAnimTimer = setTimeout(() => {
    main.classList.remove('route-enter-forward', 'route-enter-backward');
  }, 380);
}

function parseHash() {
  const raw = window.location.hash.replace(/^#/, '') || '/';
  const [pathPart, queryPart = ''] = raw.split('?');
  const path = pathPart.startsWith('/') ? pathPart : `/${pathPart}`;
  const params = new URLSearchParams(queryPart);
  return { path, params };
}

function isHeaderUsingDarkSurface() {
  if (currentSection === 'home') {
    const isScrolled = window.scrollY >= 80;
    return !isScrolled || themeStore.isDark;
  }
  return themeStore.isDark;
}

function getLogoSrc(dark) {
  return dark
    ? './assets/images/adim_adim_canakkale_logo_dark.png'
    : './assets/images/adim_adim_canakkale_logo.png';
}

function renderThemeToggleIcons() {
  return `
    <span class="theme-toggle-icons" aria-hidden="true">
      <svg class="theme-icon theme-icon--sun" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
        <circle cx="12" cy="12" r="4"></circle>
        <path d="M12 2v2"></path>
        <path d="M12 20v2"></path>
        <path d="m4.93 4.93 1.41 1.41"></path>
        <path d="m17.66 17.66 1.41 1.41"></path>
        <path d="M2 12h2"></path>
        <path d="M20 12h2"></path>
        <path d="m6.34 17.66-1.41 1.41"></path>
        <path d="m19.07 4.93-1.41 1.41"></path>
      </svg>
      <svg class="theme-icon theme-icon--moon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
        <path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z"></path>
      </svg>
    </span>
  `;
}

function syncThemeControls() {
  const isDark = themeStore.isDark;
  const label = isDark ? 'Aydınlık temaya geç' : 'Karanlık temaya geç';

  const headerBtn = document.getElementById('theme-toggle-btn');
  if (headerBtn) {
    headerBtn.setAttribute('aria-label', label);
    headerBtn.setAttribute('title', label);
    headerBtn.setAttribute('aria-pressed', String(isDark));
  }

  const headerLogo = document.querySelector('#site-header .brand-logo');
  if (headerLogo) {
    headerLogo.setAttribute('src', getLogoSrc(isHeaderUsingDarkSurface()));
  }

  const footerLogo = document.querySelector('#site-footer .brand-logo');
  if (footerLogo) {
    footerLogo.setAttribute('src', getLogoSrc(isDark));
  }

  const drawerLogo = document.querySelector('#mobile-drawer .brand-logo');
  if (drawerLogo) {
    drawerLogo.setAttribute('src', getLogoSrc(isDark));
  }

  const mobilePill = document.querySelector('#mobile-theme-toggle .mobile-theme-pill');
  if (mobilePill) {
    mobilePill.textContent = isDark ? 'Karanlık' : 'Aydınlık';
  }
}

function syncHeaderScrollState() {
  const header = document.getElementById('site-header');
  if (!header) return;
  const isHome = currentSection === 'home';
  const isMap = currentSection === 'map';
  header.classList.toggle('is-hero-overlay', isHome || isMap);
  header.classList.toggle('is-map-overlay', isMap);
  header.classList.toggle('is-scrolled', isHome && window.scrollY >= 80);

  const headerLogo = header.querySelector('.brand-logo');
  if (headerLogo) {
    headerLogo.setAttribute('src', getLogoSrc(isHeaderUsingDarkSurface()));
  }
}

function renderHeader() {
  const header = document.getElementById('site-header');
  if (!header) return;
  const count = routeStore.count;
  const isHome = currentSection === 'home';
  const isMap = currentSection === 'map';
  const isOverlay = isHome || isMap;
  const isScrolled = isHome && window.scrollY >= 80;
  const darkLogo = isHeaderUsingDarkSurface();
  const isDark = themeStore.isDark;
  const themeLabel = isDark ? 'Aydınlık temaya geç' : 'Karanlık temaya geç';

  header.classList.toggle('is-hero-overlay', isOverlay);
  header.classList.toggle('is-map-overlay', isMap);
  header.classList.toggle('is-scrolled', isScrolled);

  header.innerHTML = `
    <div class="container header-inner">
      <a class="brand-link" href="#/" aria-label="Adım Adım Çanakkale Ana Sayfa">
        ${brandLogoImg({ dark: darkLogo })}
      </a>

      <nav class="header-nav" aria-label="Ana navigasyon">
        <a class="nav-link ${currentSection === 'home' ? 'is-active' : ''}" href="#/">Ana Sayfa</a>
        <a class="nav-link ${currentSection === 'map' ? 'is-active' : ''}" href="#/harita">Harita</a>
        <a class="nav-link ${currentSection === 'nearby' ? 'is-active' : ''}" href="#/cevremi-kesfet">Çevremi Keşfet</a>
        <a class="nav-link ${currentSection === 'route-builder' ? 'is-active' : ''}" href="#/rota-olustur">Rota Oluştur</a>
        <a class="nav-link ${currentSection === 'route-view' ? 'is-active' : ''}" href="#/rota">
          <span>Rotam</span>
          ${count > 0 ? `<span class="nav-badge">${count}</span>` : ''}
        </a>
      </nav>

      <div class="header-actions">
        <button
          type="button"
          id="theme-toggle-btn"
          class="btn-icon theme-toggle-btn"
          aria-label="${themeLabel}"
          title="${themeLabel}"
          aria-pressed="${isDark}"
        >
          ${renderThemeToggleIcons()}
        </button>
        <a class="btn ${isOverlay ? 'btn-light' : 'btn-primary'} btn-sm desktop-cta" href="#/harita">
          <i data-lucide="map"></i>
          <span>Haritayı Aç</span>
        </a>
        ${
          count > 0
            ? `
              <a class="btn btn-sm btn-route-active mobile-menu-btn" href="#/rota" aria-label="Rotam (${count} durak)">
                <i data-lucide="route"></i>
                <span>${count}</span>
              </a>
            `
            : ''
        }
        <button
          type="button"
          id="open-mobile-drawer"
          class="btn-icon mobile-menu-btn"
          aria-label="Menüyü aç"
          aria-expanded="false"
        >
          <i data-lucide="menu"></i>
        </button>
      </div>
    </div>
  `;

  refreshIcons(header);
  header.querySelector('#theme-toggle-btn')?.addEventListener('click', (e) => {
    themeStore.toggle(e.currentTarget);
  });
  header.querySelector('#open-mobile-drawer')?.addEventListener('click', () => {
    openMobileDrawer();
  });
}

function renderFooter(visible) {
  const footer = document.getElementById('site-footer');
  if (!footer) return;
  footer.classList.toggle('is-hidden', !visible);
  if (!visible) return;

  footer.innerHTML = `
    <div class="container">
      <div class="footer-top">
        <div>
          <a class="brand-link" href="#/" aria-label="Adım Adım Çanakkale">
            ${brandLogoImg({ dark: themeStore.isDark, height: 42 })}
          </a>
          <p class="footer-desc">
            Çanakkale'nin tarihî ve kültürel duraklarını harita üzerinden keşfetmenizi,
            çevrenizdeki noktaları görmenizi ve kendi yürüyüş rotanızı oluşturmanızı sağlayan şehir rehberi.
          </p>
        </div>

        <nav class="footer-nav" aria-label="Alt navigasyon">
          <a href="#/">Ana Sayfa</a>
          <a href="#/harita">Harita</a>
          <a href="#/cevremi-kesfet">Çevremi Keşfet</a>
          <a href="#/rota-olustur">Rota Oluştur</a>
          <a href="#/rota">Rotam</a>
          <button type="button" class="footer-link-btn" data-open-about>Hakkında</button>
        </nav>
      </div>

      <div class="footer-bottom">
        <span>Adım Adım Çanakkale</span>
        <span>Çanakkale Kültür ve Rota Rehberi</span>
      </div>
    </div>
  `;
}

function openMobileDrawer() {
  const drawer = document.getElementById('mobile-drawer');
  if (!drawer) return;
  const count = routeStore.count;
  const isDark = themeStore.isDark;

  drawer.innerHTML = `
    <div class="mobile-drawer-backdrop" data-close-drawer></div>
    <nav class="mobile-drawer-panel" aria-label="Mobil navigasyon">
      <div class="mobile-drawer-head">
        ${brandLogoImg({ dark: isDark, height: 34 })}
        <button type="button" class="btn-icon" data-close-drawer aria-label="Menüyü kapat">
          <i data-lucide="x"></i>
        </button>
      </div>

      <a class="mobile-nav-link ${currentSection === 'home' ? 'is-active' : ''}" href="#/" data-close-drawer>
        <span>Ana Sayfa</span>
      </a>
      <a class="mobile-nav-link ${currentSection === 'map' ? 'is-active' : ''}" href="#/harita" data-close-drawer>
        <span>Harita</span>
      </a>
      <a class="mobile-nav-link ${currentSection === 'nearby' ? 'is-active' : ''}" href="#/cevremi-kesfet" data-close-drawer>
        <span>Çevremi Keşfet</span>
      </a>
      <a class="mobile-nav-link ${currentSection === 'route-builder' ? 'is-active' : ''}" href="#/rota-olustur" data-close-drawer>
        <span>Rota Oluştur</span>
      </a>
      <a class="mobile-nav-link ${currentSection === 'route-view' ? 'is-active' : ''}" href="#/rota" data-close-drawer>
        <span>Rotam</span>
        ${count > 0 ? `<span class="nav-badge">${count}</span>` : ''}
      </a>

      <div style="margin-top:auto;padding-top:16px;border-top:1px solid var(--border);">
        <button type="button" id="mobile-theme-toggle" class="mobile-theme-btn">
          <span class="mobile-theme-btn-left">
            ${renderThemeToggleIcons()}
            <span>Tema</span>
          </span>
          <span class="mobile-theme-pill">${isDark ? 'Karanlık' : 'Aydınlık'}</span>
        </button>
        <a class="btn btn-primary" style="width:100%;" href="#/harita" data-close-drawer>
          <i data-lucide="map"></i>
          <span>Haritayı Aç</span>
        </a>
      </div>
    </nav>
  `;

  refreshIcons(drawer);
  drawer.setAttribute('aria-hidden', 'false');
  drawer.classList.add('is-open');
  document.getElementById('open-mobile-drawer')?.setAttribute('aria-expanded', 'true');

  drawer.querySelector('#mobile-theme-toggle')?.addEventListener('click', (e) => {
    themeStore.toggle(e.currentTarget);
  });
  drawer.querySelectorAll('[data-close-drawer]').forEach((el) => {
    el.addEventListener('click', closeMobileDrawer);
  });
}

function closeMobileDrawer() {
  const drawer = document.getElementById('mobile-drawer');
  if (!drawer) return;
  drawer.classList.remove('is-open');
  drawer.setAttribute('aria-hidden', 'true');
  document.getElementById('open-mobile-drawer')?.setAttribute('aria-expanded', 'false');
}

function closeAboutModal() {
  document.getElementById('about-project-modal')?.remove();
}

function normalizeLifecycle(result) {
  if (typeof result === 'function') {
    return { onActivate: null, onDeactivate: null, destroy: result };
  }
  return {
    onActivate: typeof result?.onActivate === 'function' ? result.onActivate : null,
    onDeactivate: typeof result?.onDeactivate === 'function' ? result.onDeactivate : null,
    destroy: typeof result?.destroy === 'function' ? result.destroy : null,
  };
}

function pruneDetailCache(keepKey) {
  const detailKeys = [];
  for (const key of viewCache.keys()) {
    if (key.startsWith('detail:')) detailKeys.push(key);
  }
  while (detailKeys.length > MAX_CACHED_DETAILS) {
    const oldest = detailKeys.shift();
    if (!oldest || oldest === keepKey) continue;
    const entry = viewCache.get(oldest);
    if (entry) {
      entry.destroy?.();
      entry.el.remove();
      viewCache.delete(oldest);
    }
  }
}

function resolveRouteMeta(nextSection, path) {
  if (nextSection === 'map') {
    return {
      cacheKey: 'map',
      title: 'Harita — Adım Adım Çanakkale',
      showFooter: false,
      placeId: null,
    };
  }
  if (nextSection === 'nearby') {
    return {
      cacheKey: 'nearby',
      title: 'Çevremi Keşfet — Adım Adım Çanakkale',
      showFooter: true,
      placeId: null,
    };
  }
  if (nextSection === 'detail') {
    const placeId = decodeURIComponent(path.slice('/durak/'.length));
    const found = placesRepo.findById(placeId);
    return {
      cacheKey: `detail:${placeId}`,
      title: found ? `${found.name} — Adım Adım Çanakkale` : 'Durak Detayı — Adım Adım Çanakkale',
      showFooter: true,
      placeId,
    };
  }
  if (nextSection === 'dev') {
    return {
      cacheKey: 'dev',
      title: 'Geliştirici Menüsü — Adım Adım Çanakkale',
      showFooter: true,
      placeId: null,
    };
  }
  if (nextSection === 'route-builder') {
    return {
      cacheKey: 'route-builder',
      title: 'Rota Oluştur — Adım Adım Çanakkale',
      showFooter: false,
      placeId: null,
    };
  }
  if (nextSection === 'route-view') {
    return {
      cacheKey: 'route-view',
      title: `${routeStore.title} — Adım Adım Çanakkale`,
      showFooter: true,
      placeId: null,
    };
  }
  return {
    cacheKey: 'home',
    title: 'Adım Adım Çanakkale',
    showFooter: true,
    placeId: null,
  };
}

function mountViewBySection(section, pane, params, placeId) {
  if (section === 'map') return mountMapView(pane, params);
  if (section === 'nearby') return mountNearbyView(pane);
  if (section === 'detail') return mountDetailView(pane, placeId);
  if (section === 'dev') return mountDevView(pane);
  if (section === 'route-builder') return mountRouteBuilderView(pane);
  if (section === 'route-view') return mountRouteView(pane);
  return mountHomeView(pane);
}

function navigate() {
  closeMobileDrawer();
  closeAboutModal();

  const main = document.getElementById('main-content');
  if (!main) return;

  const { path, params } = parseHash();
  const normalized = path.toLowerCase();
  const nextSection = resolveSection(normalized);
  const meta = resolveRouteMeta(nextSection, path);
  const direction = getTransitionDirection(currentSection, nextSection, currentPath, normalized);

  const commitRoute = () => {
    const prevEntry = activeCacheKey ? viewCache.get(activeCacheKey) : null;

    if (prevEntry && activeCacheKey === meta.cacheKey) {
      currentSection = nextSection;
      currentPath = normalized;
      document.title = meta.title;
      prevEntry.onActivate?.(params);
      return;
    }

    if (prevEntry) {
      prevEntry.scrollY = window.scrollY;
      prevEntry.onDeactivate?.();
      prevEntry.el.hidden = true;
    }

    currentSection = nextSection;
    currentPath = normalized;
    hasMountedOnce = true;

    document.title = meta.title;
    renderFooter(meta.showFooter);

    const cached = viewCache.get(meta.cacheKey);
    if (cached) {
      viewCache.delete(meta.cacheKey);
      viewCache.set(meta.cacheKey, cached);

      cached.el.hidden = false;
      activeCacheKey = meta.cacheKey;

      const targetScrollY =
        nextSection === 'map' || nextSection === 'route-builder' ? 0 : cached.scrollY;
      window.scrollTo({ top: targetScrollY, behavior: 'instant' });
      renderHeader();
      cached.onActivate?.(params);
      return;
    }

    const pane = document.createElement('div');
    pane.className = 'view-pane';
    pane.dataset.viewKey = meta.cacheKey;
    main.appendChild(pane);

    window.scrollTo({ top: 0, behavior: 'instant' });
    renderHeader();

    const lifecycle = normalizeLifecycle(
      mountViewBySection(nextSection, pane, params, meta.placeId)
    );
    viewCache.set(meta.cacheKey, {
      el: pane,
      scrollY: 0,
      ...lifecycle,
    });
    activeCacheKey = meta.cacheKey;

    if (nextSection === 'detail') {
      pruneDetailCache(meta.cacheKey);
    }
  };

  const skipNextTransition = Boolean(window.__skipNextRouteTransition);
  if (skipNextTransition) {
    window.__skipNextRouteTransition = false;
  }

  if (skipNextTransition || !direction || prefersReducedMotion()) {
    if (activeRouteTransition) {
      try {
        activeRouteTransition.skipTransition();
      } catch {}
      activeRouteTransition = null;
    }
    clearRouteTransitionClasses();
    commitRoute();
    return;
  }

  if (typeof document.startViewTransition === 'function') {
    if (activeRouteTransition) {
      try {
        activeRouteTransition.skipTransition();
      } catch {}
      activeRouteTransition = null;
    }

    const token = ++routeTransitionToken;
    const leavingMap = currentSection === 'map' && nextSection !== 'map';
    clearRouteTransitionClasses();
    document.documentElement.classList.add(
      'route-vt-active',
      direction === 'forward' ? 'route-vt-forward' : 'route-vt-backward'
    );
    if (leavingMap) {
      document.documentElement.classList.add('route-vt-leaving-map');
    }

    const transition = document.startViewTransition(() => {
      commitRoute();
    });
    activeRouteTransition = transition;

    transition.finished.finally(() => {
      if (token === routeTransitionToken) {
        activeRouteTransition = null;
        clearRouteTransitionClasses();
        window.dispatchEvent(new CustomEvent('route-transition-end'));
      }
    });
    return;
  }

  commitRoute();
  playFallbackSlide(main, direction);
}

function openAboutModal() {
  if (document.getElementById('about-project-modal')) return;
  const host = document.createElement('div');
  host.id = 'about-project-modal';
  host.className = 'modal-backdrop';
  host.setAttribute('role', 'dialog');
  host.setAttribute('aria-modal', 'true');
  host.setAttribute('aria-label', 'Proje Hakkında');

  host.innerHTML = `
    <div class="modal-card" style="max-width:520px;">
      <div class="modal-head">
        <div style="display:flex;align-items:center;gap:12px;">
          <img src="./assets/images/app_icon.png" alt="Adım Adım Çanakkale" style="width:34px;height:34px;object-fit:contain;">
          <div>
            <h2 class="heading-card" style="font-size:1.15rem;">Adım Adım Çanakkale</h2>
            <span style="font-size:0.76rem;font-weight:600;color:var(--brand-emerald);">TÜBİTAK 2204 · Tarih ve Sosyal Kültür</span>
          </div>
        </div>
        <button type="button" class="btn-icon" data-close-about aria-label="Kapat">
          <i data-lucide="x"></i>
        </button>
      </div>
      <div class="modal-body" style="gap:14px;font-size:0.9rem;color:var(--text-secondary);">
        <div>
          <h3 style="margin:0 0 6px;font-family:var(--font-display);font-size:0.95rem;color:var(--text-primary);">Projenin Amacı</h3>
          <p style="margin:0;line-height:1.6;">
            Çanakkale'nin tarihî ve kültürel mirasını etkileşimli harita üzerinde fotoğraflar,
            tarihçe metinleri ve adım adım yürüyüş rotalarıyla herkes için erişilebilir ve
            akılda kalıcı biçimde sunmak.
          </p>
        </div>
        <div>
          <h3 style="margin:0 0 6px;font-family:var(--font-display);font-size:0.95rem;color:var(--text-primary);">Nasıl Kullanılır?</h3>
          <ul style="margin:0;padding-left:18px;line-height:1.65;">
            <li>Haritada uydu ve sokak görünümü arasında geçiş yapıp duraklara tıklayabilirsiniz.</li>
            <li><strong>Çevremi Keşfet</strong> ile konumunuza en yakın tarihî noktaları mesafesine göre görebilirsiniz.</li>
            <li><strong>Rota Oluştur</strong> ile görmek istediğiniz durakları sıralayıp kendi yürüyüş planınızı kaydedebilirsiniz.</li>
          </ul>
        </div>
        <div style="display:flex;justify-content:flex-end;padding-top:6px;">
          <button type="button" class="btn btn-primary btn-sm" data-close-about>Kapat</button>
        </div>
      </div>
    </div>
  `;

  document.body.appendChild(host);
  refreshIcons(host);

  const close = () => host.remove();
  host.addEventListener('click', (e) => {
    if (e.target === host || e.target.closest('[data-close-about]')) close();
  });
}

document.addEventListener('click', (e) => {
  if (e.target.closest('[data-open-about]')) {
    e.preventDefault();
    openAboutModal();
    return;
  }

  const toggleBtn = e.target.closest('[data-toggle-route]');
  if (toggleBtn) {
    e.preventDefault();
    const id = toggleBtn.getAttribute('data-toggle-route');
    const place = placesRepo.findById(id);
    const added = routeStore.toggle(id);
    if (place) {
      showToast(
        added ? `${place.name} rotanıza eklendi.` : `${place.name} rotanızdan çıkarıldı.`,
        added ? { label: 'Rotayı Gör', href: '#/rota-olustur' } : null
      );
    }
    return;
  }

  if (e.target.closest('[data-retry-places]')) {
    placesRepo.load(true);
  }
});

routeStore.subscribe(() => {
  renderHeader();
});

themeStore.subscribe(() => {
  syncThemeControls();
});

window.addEventListener('scroll', syncHeaderScrollState, { passive: true });
window.addEventListener('hashchange', navigate);
window.addEventListener('keydown', (e) => {
  if (e.key === 'Escape') {
    closeMobileDrawer();
    closeAboutModal();
  }
});

initImageFallbackHandler();
initDevPalette();
placesRepo.ensureLoaded();
navigate();
