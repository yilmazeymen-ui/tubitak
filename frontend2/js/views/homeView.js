/**
 * 1. Ana Sayfa — Sinematik Hero + Kenardan Sarılarak Dönen Saat Kulesi Tiyatrosu
 *
 * Koreografi (Masaüstü):
 * - Bölüm 1 (Kule en sağda +38vw): Görseller kulenin içinden çıkar -> hep birlikte kuleye geri girer.
 * - Geçiş 1->2: Kule ortadan geçmeden sağ kenardan çıkar, sol kenardan girer (-38vw).
 * - Bölüm 2 (Kule en solda -38vw): Çevremi Keşfet metni sağda; görseller kuleden sağa çıkar -> geri girer.
 * - Geçiş 2->3: Kule sol kenardan çıkar, sağ kenardan girer (+38vw).
 * - Bölüm 3 (Kule en sağda +38vw): Rehberli Rota metni solda; görseller kuleden çıkar -> geri girer.
 * - Final (Bölüm 4): Kule sağdan çıkıp tam ortadan aşağıdan yukarıya doğru fışkırır!
 */

import { placesRepo } from '../api.js';
import { loadDevPalette } from '../devPalette.js';
import { routeStore } from '../routeStore.js';
import { clamp01, createScrollChoreography, lerp } from '../scrollChoreography.js?v=44';
import { esc, observeReveals, refreshIcons } from '../ui.js';

function smoothstep(t) {
  const x = clamp01(t);
  return x * x * (3 - 2 * x);
}

function easeOutCubic(t) {
  const x = clamp01(t);
  return 1 - Math.pow(1 - x, 3);
}

function renderAdventureTrailsSvg() {
  const w = 1440;
  const h = 900;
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

function renderHomeBackgroundSvg(mode) {
  if (mode === 'none') return '';
  if (mode === 'adventure-trails') return renderAdventureTrailsSvg();

  const count = 38;
  const w = 1440;
  const h = 900;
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

    lines.push(
      `<polyline points="${x0},0 ${x1},${y1} ${x2},${y2} ${x3},${h}" />`
    );
  }

  return `
    <div class="home-lines-layer" aria-hidden="true">
      <svg viewBox="0 0 ${w} ${h}" preserveAspectRatio="none" fill="none">
        ${lines.join('')}
      </svg>
    </div>
  `;
}

const FALLBACK_PHOTOS = [
  './assets/images/cimenlik_kalesi/2.jpg',
  './assets/images/saat_kulesi/2.jpg',
  './assets/images/truva_ati/1.jpg',
  './assets/images/yali_camii/1.jpg',
  './assets/images/aynali_carsi/1.jpg',
  './assets/images/cimenlik_kalesi/1.jpg',
  './assets/images/saat_kulesi/1.jpg',
  './assets/images/truva_ati/2.jpg',
  './assets/images/yali_camii/2.jpg',
];

export function mountHomeView(container) {
  let choreography = null;
  let pointerCleanup = () => {};
  let coverflowCleanup = () => {};
  let ringResizeCleanup = () => {};
  let revealCleanup = () => {};
  let coverflowLayout = null;
  let isActive = true;
  let lastBgMode = loadDevPalette().backgroundMode;
  let lastPlacesCount = -1;
  let needsPlacesRender = false;

  function getPhotos9() {
    const apiUrls = placesRepo.places
      .filter((p) => p.photos && p.photos.length > 0)
      .slice(0, 9)
      .map((p) => ({ url: p.photos[0].url, name: p.name }));

    const result = [];
    for (let i = 0; i < 9; i++) {
      result.push(
        apiUrls[i] || { url: FALLBACK_PHOTOS[i % FALLBACK_PHOTOS.length], name: 'Çanakkale' }
      );
    }
    return result;
  }

  function render() {
    choreography?.destroy();
    choreography = null;
    pointerCleanup();
    coverflowCleanup();
    revealCleanup();

    const photos = getPhotos9();
    lastBgMode = loadDevPalette().backgroundMode;
    lastPlacesCount = placesRepo.places.length;
    const bgSvg = renderHomeBackgroundSvg(lastBgMode);
    const totalPlaces = placesRepo.places.length;
    const firstPlaceId = placesRepo.places[0]?.id || '';
    const guidedHref = firstPlaceId
      ? `#/harita?yer=${encodeURIComponent(firstPlaceId)}`
      : '#/harita';
    const savedCount = routeStore.count;

    container.innerHTML = `
      <!-- 00 · SİNEMATİK HERO -->
      <section id="chapter-hero" class="scroll-track hero-scroll-track" aria-label="Adım Adım Çanakkale giriş">
        <div class="sticky-stage hero-sticky-stage">
          <div id="hero-portal-frame" class="hero-portal-frame">
            <div id="hero-parallax-layer" class="hero-bg-media">
              <img
                src="./assets/images/cimenlik_kalesi/2.jpg"
                alt="Çanakkale Boğazı ve Çimenlik Kalesi"
              >
            </div>
            <div class="hero-bg-scrim" aria-hidden="true"></div>

            <div id="hero-copy-layer" class="hero-content">
              <div class="container">
                <div class="hero-copy">
                  <h1 class="hero-headline">
                    Çanakkale'yi<br>
                    <span class="serif-accent">adım adım</span> keşfet.
                  </h1>
                  <p class="hero-sub">
                    Tarihî durakları haritada incele, çevrendeki noktaları bul ve kendi yürüyüş rotanı oluştur.
                  </p>
                  <div class="hero-actions">
                    <a class="btn btn-light" href="#/harita">
                      <i data-lucide="map"></i>
                      <span>Haritayı Keşfet</span>
                      <i data-lucide="arrow-right" class="arrow-shift"></i>
                    </a>
                    <a class="btn btn-outline-light" href="#/cevremi-kesfet">
                      <i data-lucide="locate-fixed"></i>
                      <span>Çevremi Keşfet</span>
                    </a>
                    <a
                      class="dev-secret-trigger"
                      href="#/dev"
                      aria-label="Geliştirici Menüsü"
                      tabindex="-1"
                    ></a>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </section>

      <!-- SAAT KULESİ TİYATRO SAHNESİ (640vh scroll track -> tek 100vh sticky sahne) -->
      <div id="tower-theater-track" class="tower-theater-track">
        <div class="tower-theater-stage">
          ${bgSvg}

          <!-- Kuleden çıkıp kuleye geri dönen görsel katmanı (kulenin hemen arkasında) -->
          <div class="tower-burst-layer" aria-hidden="true">
            <!-- Sahne 1 görselleri (Sağdaki kuleden sola doğru çıkar) -->
            <div class="burst-group" data-burst-group="0" data-burst-dir="from-right">
              <figure class="burst-photo" data-burst-card="0"><img src="${esc(photos[0].url)}" alt="${esc(photos[0].name)}" loading="lazy"></figure>
              <figure class="burst-photo" data-burst-card="1"><img src="${esc(photos[1].url)}" alt="${esc(photos[1].name)}" loading="lazy"></figure>
              <figure class="burst-photo" data-burst-card="2"><img src="${esc(photos[2].url)}" alt="${esc(photos[2].name)}" loading="lazy"></figure>
            </div>

            <!-- Sahne 2 görselleri (Soldaki kuleden sağa doğru çıkar) -->
            <div class="burst-group" data-burst-group="1" data-burst-dir="from-left">
              <figure class="burst-photo" data-burst-card="0"><img src="${esc(photos[3].url)}" alt="${esc(photos[3].name)}" loading="lazy"></figure>
              <figure class="burst-photo" data-burst-card="1"><img src="${esc(photos[4].url)}" alt="${esc(photos[4].name)}" loading="lazy"></figure>
              <figure class="burst-photo" data-burst-card="2"><img src="${esc(photos[5].url)}" alt="${esc(photos[5].name)}" loading="lazy"></figure>
            </div>

            <!-- Sahne 3 görselleri (Sağdaki kuleden sola doğru çıkar) -->
            <div class="burst-group" data-burst-group="2" data-burst-dir="from-right">
              <figure class="burst-photo" data-burst-card="0"><img src="${esc(photos[6].url)}" alt="${esc(photos[6].name)}" loading="lazy"></figure>
              <figure class="burst-photo" data-burst-card="1"><img src="${esc(photos[7].url)}" alt="${esc(photos[7].name)}" loading="lazy"></figure>
              <figure class="burst-photo" data-burst-card="2"><img src="${esc(photos[8].url)}" alt="${esc(photos[8].name)}" loading="lazy"></figure>
            </div>
          </div>

          <!-- Çanakkale Saat Kulesi SVG Aktörü (kenarlardan sararak hareket eder, finalde ortadan fışkırır) -->
          <div id="clock-tower-actor" class="clock-tower-actor" aria-hidden="true">
            <img
              class="clock-tower-svg"
              src="./assets/images/canakkale_saat_kulesi.svg"
              alt="Çanakkale Saat Kulesi"
            >
          </div>

          <!-- 4 Sahne Metin Katmanı -->
          <div class="container theater-scenes-layer">
            <!-- Sahne 1: Solda metin (Kule en sağda) -->
            <section class="theater-scene theater-scene--left is-active" data-theater-scene="0" aria-labelledby="ts1-title">
              <div class="tower-copy-box is-theater">
                <span class="eyebrow">01 · ETKİLEŞİMLİ HARİTA</span>
                <h2 id="ts1-title" class="heading-section tower-title">
                  Çanakkale'yi <span class="serif-accent">haritada</span> keşfedin.
                </h2>
                <p class="tower-desc">
                  Uydu ve sokak görünümü arasında geçiş yapın; her tarihî durağa tıklayıp
                  fotoğraf galerisine ve tarihçesine harita üzerinden anında ulaşın.
                </p>
                <div class="tower-actions">
                  <span class="btn-ring-wrap" data-btn-ring="0">
                    <a class="btn btn-light" href="#/harita">
                      <i data-lucide="map"></i>
                      <span>Haritayı Aç${totalPlaces > 0 ? ` (${totalPlaces} durak)` : ''}</span>
                      <i data-lucide="arrow-right" class="arrow-shift"></i>
                    </a>
                    <svg class="btn-progress-svg" aria-hidden="true">
                      <rect class="btn-progress-track" pathLength="100" />
                      <rect class="btn-progress-stroke" pathLength="100" />
                    </svg>
                  </span>
                </div>
              </div>
            </section>

            <!-- Sahne 2: Sağda metin (Kule en solda) -->
            <section class="theater-scene theater-scene--right" data-theater-scene="1" aria-labelledby="ts2-title">
              <div class="tower-copy-box is-theater">
                <span class="eyebrow">02 · KONUM TABANLI KEŞİF</span>
                <h2 id="ts2-title" class="heading-section tower-title">
                  Çevrenizi <span class="serif-accent">anında</span> keşfedin.
                </h2>
                <p class="tower-desc">
                  Bulunduğunuz konuma en yakın tarihî yapıları gerçek mesafesi ve
                  tahmini yürüyüş süresiyle sırayla görün, dilediğiniz noktaya hemen geçin.
                </p>
                <div class="tower-actions">
                  <span class="btn-ring-wrap" data-btn-ring="1">
                    <a class="btn btn-light" href="#/cevremi-kesfet">
                      <i data-lucide="locate-fixed"></i>
                      <span>Yakınımdakileri Keşfet</span>
                      <i data-lucide="arrow-right" class="arrow-shift"></i>
                    </a>
                    <svg class="btn-progress-svg" aria-hidden="true">
                      <rect class="btn-progress-track" pathLength="100" />
                      <rect class="btn-progress-stroke" pathLength="100" />
                    </svg>
                  </span>
                </div>
              </div>
            </section>

            <!-- Sahne 3: Solda metin (Kule en sağda) -->
            <section class="theater-scene theater-scene--left" data-theater-scene="2" aria-labelledby="ts3-title">
              <div class="tower-copy-box is-theater">
                <span class="eyebrow">03 · REHBERLİ YÜRÜYÜŞ ROTASI</span>
                <h2 id="ts3-title" class="heading-section tower-title">
                  Adım adım <span class="serif-accent">tarihî</span> rota.
                </h2>
                <p class="tower-desc">
                  Özenle sıralanmış tarihî durakları sırasıyla takip edin; Çanakkale'nin
                  merkezindeki kültürel mirası başından sonuna eksiksiz deneyimleyin.
                </p>
                <div class="tower-actions">
                  <span class="btn-ring-wrap" data-btn-ring="2">
                    <a class="btn btn-light" href="${guidedHref}">
                      <i data-lucide="footprints"></i>
                      <span>Rotaya Başla</span>
                      <i data-lucide="arrow-right" class="arrow-shift"></i>
                    </a>
                    <svg class="btn-progress-svg" aria-hidden="true">
                      <rect class="btn-progress-track" pathLength="100" />
                      <rect class="btn-progress-stroke" pathLength="100" />
                    </svg>
                  </span>
                </div>
              </div>
            </section>

            <!-- Sahne 4: Kutusuz üst başlık + Etkileşimli Tarihî Yerler Vitrini (Saat Kulesi gizli) -->
            <section class="theater-scene theater-scene--finale" data-theater-scene="3" aria-labelledby="ts4-title">
              <div class="finale-showcase-layout">
                <div class="finale-top-copy">
                  <span class="eyebrow">04 · KİŞİSEL ROTA OLUŞTURUCU</span>
                  <h2 id="ts4-title" class="heading-section tower-title" style="font-size:clamp(1.85rem,3vw,2.65rem);">
                    Nereleri görmek <span class="serif-accent">istiyorsun?</span>
                  </h2>
                  <p class="tower-desc" style="margin:10px auto 18px;max-width:560px;font-size:0.94rem;">
                    Görmek istediğin durakları seç, sırasını düzenle ve kendi Çanakkale yürüyüş planını oluştur.
                  </p>
                  <div class="tower-actions" id="finale-route-actions" style="justify-content:center;">
                    <span class="btn-ring-wrap" data-btn-ring="3">
                      <a class="btn btn-light btn-sm" href="#/rota-olustur">
                        <i data-lucide="route"></i>
                        <span>Rota Oluştur</span>
                        <i data-lucide="arrow-right" class="arrow-shift"></i>
                      </a>
                      <svg class="btn-progress-svg" aria-hidden="true">
                        <rect class="btn-progress-track" pathLength="100" />
                        <rect class="btn-progress-stroke" pathLength="100" />
                      </svg>
                    </span>
                    ${
                      savedCount > 0
                        ? `
                          <a class="btn btn-outline-light btn-sm" href="#/rota">
                            <i data-lucide="bookmark"></i>
                            <span>Kayıtlı Rotam (${savedCount})</span>
                          </a>
                        `
                        : `
                          <button type="button" class="btn btn-outline-light btn-sm" data-open-about>
                            <i data-lucide="info"></i>
                            <span>Proje Hakkında</span>
                          </button>
                        `
                    }
                  </div>
                </div>

                <!-- Örnek görseldeki gibi ortada geniş fotoğraf + iki yanda kademeli daralan şerit vitrin -->
                <div class="heritage-coverflow" id="heritage-coverflow">
                  <button type="button" class="coverflow-nav" id="cf-prev" aria-label="Önceki durak">
                    <i data-lucide="chevron-left"></i>
                  </button>
                  <div class="coverflow-stage" id="cf-stage"></div>
                  <button type="button" class="coverflow-nav" id="cf-next" aria-label="Sonraki durak">
                    <i data-lucide="chevron-right"></i>
                  </button>
                </div>
                <div class="coverflow-caption" id="cf-caption"></div>
              </div>
            </section>
          </div>
        </div>
      </div>

      <!-- 05 · KURUMUMUZ -->
      <section class="institution-section" aria-labelledby="institution-title">
        <div class="institution-bg-media" aria-hidden="true">
          <img
            src="./assets/images/canakkale_aihl.jpg?v=2"
            alt=""
            loading="lazy"
          >
        </div>
        <div class="institution-scrim" aria-hidden="true"></div>
        ${bgSvg}

        <div class="container institution-inner">
          <div class="institution-copy" data-reveal>
            <span class="eyebrow">05 · KURUMUMUZ</span>
            <h2 id="institution-title" class="heading-section institution-title">
              Çanakkale Anadolu <span class="serif-accent">İmam Hatip Lisesi</span>
            </h2>
            <p class="institution-desc">
              Köklerinden aldığı güçle geleceği inşa eden, araştıran, sorgulayan ve üreten
              nesillerin merkezi. Okulumuz, akademik ve kültürel başarılarının yanı sıra
              TÜBİTAK projeleriyle bölgesinde öne çıkmaktadır.
            </p>
            <div class="institution-actions">
              <a
                class="btn btn-light"
                href="https://canakkaleihl.meb.k12.tr/"
                target="_blank"
                rel="noopener noreferrer"
              >
                <span>Resmî Siteyi Ziyaret Et</span>
                <i data-lucide="arrow-up-right" class="arrow-shift"></i>
              </a>
              <button type="button" class="btn btn-outline-light" data-open-about>
                <i data-lucide="info"></i>
                <span>Proje Hakkında</span>
              </button>
            </div>
          </div>
        </div>
      </section>
    `;

    refreshIcons(container);
    revealCleanup = observeReveals(container);
    setupCoverflow();
    setupChoreography();
    setupPointerParallax();
  }

  function setupCoverflow() {
    const stage = container.querySelector('#cf-stage');
    const captionEl = container.querySelector('#cf-caption');
    const prevBtn = container.querySelector('#cf-prev');
    const nextBtn = container.querySelector('#cf-next');
    if (!stage) return;

    const apiPlaces = placesRepo.places
      .filter((p) => p.photos && p.photos.length > 0)
      .map((p) => ({
        id: p.id,
        name: p.name,
        url: p.photos[0].url,
      }));

    const items =
      apiPlaces.length >= 5
        ? apiPlaces
        : FALLBACK_PHOTOS.map((url, idx) => ({
            id: '',
            name: `Çanakkale Durağı ${idx + 1}`,
            url,
          }));

    const n = items.length;

    // Tüm kartları bir kez DOM'a yerleştir -> gerçek 60fps akıcı animasyon!
    stage.innerHTML = items
      .map(
        (item, idx) => `
          <div class="cf-item" data-cf-idx="${idx}" role="button" tabindex="0" aria-label="${esc(item.name)}">
            <img src="${esc(item.url)}" alt="${esc(item.name)}" draggable="false" loading="lazy">
          </div>
        `
      )
      .join('');

    const cardEls = Array.from(stage.querySelectorAll('.cf-item'));

    let currentPos = 0;
    let targetPos = 0;
    let isDragging = false;
    let dragStartX = 0;
    let dragStartTarget = 0;
    let totalDragDist = 0;
    let lastVelocity = 0;
    let lastDragX = 0;
    let lastCaptionIdx = -1;
    let rafId = null;
    let disposed = false;

    function wrapDiff(index, center) {
      let d = index - center;
      while (d > n / 2) d -= n;
      while (d < -n / 2) d += n;
      return d;
    }

    function updateCaption(centerFloat) {
      const snapped = ((Math.round(centerFloat) % n) + n) % n;
      if (snapped === lastCaptionIdx) return;
      lastCaptionIdx = snapped;
      if (!captionEl) return;
      const item = items[snapped];
      const href = item.id ? `#/durak/${encodeURIComponent(item.id)}` : '#/harita';
      captionEl.innerHTML = `<a href="${href}">${esc(item.name)}</a>`;
    }

    function layoutCards(pos) {
      const mobile = window.innerWidth < 1024;
      const centerW = mobile ? Math.min(window.innerWidth * 0.72, 330) : 430;
      const centerH = mobile ? 205 : 292;
      const baseSideW = mobile ? 42 : 70;
      const sideGap = mobile ? 10 : 12;
      const maxVisible = mobile ? 2.4 : 4.6;

      const widthAt = (abs) => {
        const focus = clamp01(1 - abs);
        const sideW = Math.max(28, baseSideW - Math.max(0, abs - 1) * 12);
        return lerp(sideW, centerW, smoothstep(focus));
      };

      // 0, 1, 2, 3, 4, 5 tam adımlarındaki tam X merkezleri (monoton, kesintisiz)
      const slotX = [0];
      for (let k = 1; k <= 6; k++) {
        const prevW = widthAt(k - 1);
        const currW = widthAt(k);
        slotX.push(slotX[k - 1] + prevW / 2 + sideGap + currW / 2);
      }

      const xAt = (d) => {
        const abs = Math.abs(d);
        const k = Math.min(5, Math.floor(abs));
        const frac = abs - k;
        const mag = lerp(slotX[k], slotX[k + 1], frac);
        return d < 0 ? -mag : mag;
      };

      for (let idx = 0; idx < n; idx++) {
        const el = cardEls[idx];
        const d = wrapDiff(idx, pos);
        const abs = Math.abs(d);

        if (abs > maxVisible) {
          el.style.opacity = '0';
          el.style.pointerEvents = 'none';
          continue;
        }

        const focus = clamp01(1 - abs);
        const w = widthAt(abs);
        const h = Math.max(122, centerH - abs * 36);
        const x = xAt(d);
        const opacity =
          clamp01(1 - Math.max(0, abs - (maxVisible - 1.0)) / 1.0) *
          lerp(0.88, 1.0, focus);
        const brightness = lerp(0.62, 1.0, focus);
        const isCenter = abs < 0.35;

        el.style.width = `${w.toFixed(1)}px`;
        el.style.height = `${h.toFixed(1)}px`;
        el.style.transform = `translate3d(${x.toFixed(1)}px, 0, 0)`;
        el.style.opacity = opacity.toFixed(3);
        el.style.zIndex = String(Math.round(50 - abs * 8));
        el.style.filter = `brightness(${brightness.toFixed(2)})`;
        el.style.pointerEvents = '';
        el.classList.toggle('is-center', isCenter);
      }

      updateCaption(pos);
    }

    function tick() {
      rafId = null;
      if (disposed) return;

      const diff = targetPos - currentPos;
      if (Math.abs(diff) > 0.0008 || isDragging) {
        currentPos += diff * (isDragging ? 0.32 : 0.14);
        layoutCards(currentPos);
        rafId = requestAnimationFrame(tick);
      } else {
        currentPos = targetPos;
        layoutCards(currentPos);
      }
    }

    function startAnim() {
      if (rafId === null && !disposed) {
        rafId = requestAnimationFrame(tick);
      }
    }

    function stepBy(delta) {
      targetPos = Math.round(targetPos) + delta;
      startAnim();
    }

    const isFinaleActive = () => {
      const finaleScene = container.querySelector('[data-theater-scene="3"]');
      return !finaleScene || finaleScene.classList.contains('is-active');
    };

    // Fare / Dokunmatik sürükleme
    const onPointerDown = (e) => {
      if (!isFinaleActive()) return;
      if (e.button !== undefined && e.button !== 0) return;
      isDragging = true;
      dragStartX = e.clientX;
      lastDragX = e.clientX;
      dragStartTarget = targetPos;
      totalDragDist = 0;
      lastVelocity = 0;
      stage.classList.add('is-dragging');
      stage.setPointerCapture?.(e.pointerId);
      startAnim();
    };

    const onPointerMove = (e) => {
      if (!isDragging) return;
      const dx = e.clientX - dragStartX;
      totalDragDist = Math.max(totalDragDist, Math.abs(dx));
      lastVelocity = e.clientX - lastDragX;
      lastDragX = e.clientX;
      // 160px sürükleme = 1 kart geçişi
      targetPos = dragStartTarget - dx / 160;
      startAnim();
    };

    const onPointerUp = (e) => {
      if (!isDragging) return;
      isDragging = false;
      stage.classList.remove('is-dragging');
      try {
        stage.releasePointerCapture?.(e.pointerId);
      } catch {}

      // Hafif ivme ekleyip en yakın karta yumuşakça oturt
      const momentum = -lastVelocity * 0.025;
      targetPos = Math.round(targetPos + momentum);
      startAnim();
    };

    // Karta tıklama (sürükleme yapılmadıysa)
    const onStageClick = (e) => {
      if (!isFinaleActive()) return;
      if (totalDragDist > 8) {
        totalDragDist = 0;
        return;
      }
      const card = e.target.closest('.cf-item');
      if (!card) return;
      const idx = Number(card.getAttribute('data-cf-idx'));
      const d = wrapDiff(idx, Math.round(targetPos));
      if (Math.abs(d) < 0.2) {
        const item = items[idx];
        if (item?.id) {
          window.location.hash = `#/durak/${encodeURIComponent(item.id)}`;
        }
      } else {
        targetPos = Math.round(targetPos) + d;
        startAnim();
      }
    };

    const onStageKeyDown = (e) => {
      if (e.key !== 'Enter' && e.key !== ' ') return;
      const card = e.target.closest('.cf-item');
      if (!card) return;
      e.preventDefault();
      const idx = Number(card.getAttribute('data-cf-idx'));
      const d = wrapDiff(idx, Math.round(targetPos));
      if (Math.abs(d) < 0.2) {
        const item = items[idx];
        if (item?.id) {
          window.location.hash = `#/durak/${encodeURIComponent(item.id)}`;
        }
      } else {
        targetPos = Math.round(targetPos) + d;
        startAnim();
      }
    };

    // Klavye ok tuşları (Sahne 4 aktifken)
    const onKeyDown = (e) => {
      if (!isActive || !isFinaleActive()) return;
      if (e.key === 'ArrowRight') {
        e.preventDefault();
        stepBy(1);
      } else if (e.key === 'ArrowLeft') {
        e.preventDefault();
        stepBy(-1);
      }
    };

    const onResize = () => {
      if (!isActive) return;
      layoutCards(currentPos);
    };

    coverflowLayout = () => layoutCards(currentPos);

    prevBtn?.addEventListener('click', () => stepBy(-1));
    nextBtn?.addEventListener('click', () => stepBy(1));
    stage.addEventListener('pointerdown', onPointerDown);
    stage.addEventListener('pointermove', onPointerMove);
    stage.addEventListener('pointerup', onPointerUp);
    stage.addEventListener('pointercancel', onPointerUp);
    stage.addEventListener('click', onStageClick);
    stage.addEventListener('keydown', onStageKeyDown);
    window.addEventListener('keydown', onKeyDown);
    window.addEventListener('resize', onResize);

    layoutCards(currentPos);

    coverflowCleanup = () => {
      disposed = true;
      coverflowLayout = null;
      if (rafId !== null) cancelAnimationFrame(rafId);
      stage.removeEventListener('pointerdown', onPointerDown);
      stage.removeEventListener('pointermove', onPointerMove);
      stage.removeEventListener('pointerup', onPointerUp);
      stage.removeEventListener('pointercancel', onPointerUp);
      stage.removeEventListener('click', onStageClick);
      stage.removeEventListener('keydown', onStageKeyDown);
      window.removeEventListener('keydown', onKeyDown);
      window.removeEventListener('resize', onResize);
    };
  }

  /**
   * Eşik tetikli tam animasyon: belirli aralığa girildiğinde 3 görsel peş peşe
   * tam yerine oturur ve sabit kalır; aralıktan çıkıldığında hepsi tek seferde
   * kuleye geri girer (yarıda asılı kalma olmaz).
   */
  function syncBurstGroup(groupEl, isOpen) {
    if (!groupEl) return;
    groupEl.classList.toggle('is-open', isOpen);
  }

  function syncBtnRingGeometry() {
    container.querySelectorAll('[data-btn-ring]').forEach((wrap) => {
      const btn = wrap.querySelector('.btn');
      const svg = wrap.querySelector('.btn-progress-svg');
      const rects = wrap.querySelectorAll('rect');
      if (!btn || !svg || !rects.length || btn.offsetWidth === 0) return;
      const pad = 6;
      const w = Math.ceil(btn.offsetWidth + pad * 2);
      const h = Math.ceil(btn.offsetHeight + pad * 2);
      svg.setAttribute('width', String(w));
      svg.setAttribute('height', String(h));
      svg.setAttribute('viewBox', `0 0 ${w} ${h}`);
      const rx = ((h - 3) / 2).toFixed(1);
      rects.forEach((r) => {
        r.setAttribute('x', '1.5');
        r.setAttribute('y', '1.5');
        r.setAttribute('width', String(Math.max(1, w - 3)));
        r.setAttribute('height', String(Math.max(1, h - 3)));
        r.setAttribute('rx', rx);
        r.setAttribute('ry', rx);
      });
    });
  }

  function setupChoreography() {
    const heroTrack = container.querySelector('#chapter-hero');
    const heroBg = container.querySelector('#hero-parallax-layer');
    const heroCopy = container.querySelector('#hero-copy-layer');

    const theaterTrack = container.querySelector('#tower-theater-track');
    const tower = container.querySelector('#clock-tower-actor');
    const scenes = Array.from(container.querySelectorAll('[data-theater-scene]'));
    const burst0 = container.querySelector('[data-burst-group="0"]');
    const burst1 = container.querySelector('[data-burst-group="1"]');
    const burst2 = container.querySelector('[data-burst-group="2"]');

    function setBtnRingProgress(index, ratio) {
      const wrap = container.querySelector(`[data-btn-ring="${index}"]`);
      if (!wrap) return;
      const stroke = wrap.querySelector('.btn-progress-stroke');
      if (!stroke) return;
      const p = clamp01(ratio);
      stroke.style.strokeDashoffset = (100 * (1 - p)).toFixed(2);
      wrap.classList.toggle('is-complete', p >= 0.99);
    }

    requestAnimationFrame(syncBtnRingGeometry);
    window.addEventListener('resize', syncBtnRingGeometry, { passive: true });
    ringResizeCleanup = () => window.removeEventListener('resize', syncBtnRingGeometry);

    choreography = createScrollChoreography({
      damping: 0.14,
      tracks: [
        // 00 · Hero yavaş parallax
        {
          el: heroTrack,
          onUpdate({ desktop }) {
            if (!heroBg || !heroCopy) return;
            if (!desktop) {
              heroBg.style.transform = '';
              heroCopy.style.transform = '';
              heroCopy.style.opacity = '';
              return;
            }
            const vh = window.innerHeight || 800;
            const y = Math.min(window.scrollY, vh * 1.15);
            const p = clamp01(y / (vh * 0.72));

            heroBg.style.transform = `translate3d(0, ${(y * 0.68).toFixed(1)}px, 0)`;
            heroCopy.style.transform = `translate3d(0, ${(-p * 56).toFixed(1)}px, 0)`;
            heroCopy.style.opacity = clamp01(1 - p * 1.25).toFixed(3);
          },
        },

        // 01–04 · Kenardan Sararak Dönen Saat Kulesi + Görsel Çıkış/Geri Giriş + Ortadan Fışkırma
        {
          el: theaterTrack,
          onUpdate({ progress, desktop }) {
            if (!tower) return;
            if (!desktop) {
              tower.style.transform = '';
              tower.style.opacity = '';
              scenes.forEach((s) => s.classList.add('is-active'));
              return;
            }

            let xVw = 38;
            let yVh = 6;
            let op = 1;

            if (progress < 0.24) {
              // BÖLÜM 1: Kule en sağda (+38vw), çatı ve saat kadranı görünür
              const t = progress / 0.24;
              xVw = 38;
              yVh = lerp(12, -32, t);
              op = 1;
            } else if (progress < 0.28) {
              // GEÇİŞ 1->2a: Kule daha da sağa gidip ekranın sağından çıkar
              const t = smoothstep((progress - 0.24) / 0.04);
              xVw = lerp(38, 68, t);
              yVh = -32;
              op = 1 - t;
            } else if (progress < 0.32) {
              // GEÇİŞ 1->2b: Ortadan geçmeden sol kenardan ekrana girer (-68vw -> -38vw)
              const t = smoothstep((progress - 0.28) / 0.04);
              xVw = lerp(-68, -38, t);
              yVh = -68;
              op = t;
            } else if (progress < 0.52) {
              // BÖLÜM 2: Kule en solda (-38vw), gövde aşağı doğru ilerler
              const t = (progress - 0.32) / 0.20;
              xVw = -38;
              yVh = lerp(-68, -118, t);
              op = 1;
            } else if (progress < 0.56) {
              // GEÇİŞ 2->3a: Kule daha da sola gidip ekranın solundan çıkar
              const t = smoothstep((progress - 0.52) / 0.04);
              xVw = lerp(-38, -68, t);
              yVh = -118;
              op = 1 - t;
            } else if (progress < 0.60) {
              // GEÇİŞ 2->3b: Ortadan geçmeden sağ kenardan ekrana girer (+68vw -> +38vw)
              const t = smoothstep((progress - 0.56) / 0.04);
              xVw = lerp(68, 38, t);
              yVh = -132;
              op = t;
            } else if (progress < 0.78) {
              // BÖLÜM 3: Kule en sağda (+38vw), alt gövde görünür
              const t = (progress - 0.60) / 0.18;
              xVw = 38;
              yVh = lerp(-132, -172, t);
              op = 1;
            } else if (progress < 0.82) {
              // GEÇİŞ 3->4: Kule sağ kenardan çıkıp kaybolur (Bölüm 4'te ortadan çıkmaz)
              const t = smoothstep((progress - 0.78) / 0.04);
              xVw = lerp(38, 68, t);
              yVh = -172;
              op = 1 - t;
            } else {
              // BÖLÜM 4: Saat Kulesi görünmez, sahne tamamen vitrin ve rota bölümüne kalır
              xVw = 68;
              yVh = -172;
              op = 0;
            }

            tower.style.transform = `translate3d(${xVw.toFixed(2)}vw, ${yVh.toFixed(2)}vh, 0)`;
            tower.style.opacity = op.toFixed(3);

            // Eşik tetikli görsel çıkış/geri giriş: tetiklenince animasyon sonuna kadar oynar ve sabit kalır
            syncBurstGroup(burst0, progress >= 0.05 && progress < 0.21);
            syncBurstGroup(burst1, progress >= 0.34 && progress < 0.49);
            syncBurstGroup(burst2, progress >= 0.62 && progress < 0.75);

            // Buton çevresini 1 tam tur saran scroll outline ilerlemesi
            setBtnRingProgress(0, progress / 0.24);
            setBtnRingProgress(1, (progress - 0.32) / 0.20);
            setBtnRingProgress(2, (progress - 0.60) / 0.18);
            setBtnRingProgress(3, (progress - 0.82) / 0.18);

            // Aktif sahne metni
            let activeScene = 0;
            if (progress >= 0.82) activeScene = 3;
            else if (progress >= 0.56) activeScene = 2;
            else if (progress >= 0.28) activeScene = 1;

            scenes.forEach((el, i) => {
              el.classList.toggle('is-active', i === activeScene);
            });
          },
        },
      ],
    });
  }

  function setupPointerParallax() {
    const heroStage = container.querySelector('#chapter-hero');
    const heroImg = container.querySelector('#hero-parallax-layer img');
    if (!heroStage || !heroImg) return;

    const onMove = (e) => {
      if (window.innerWidth < 1024) return;
      const nx = (e.clientX / window.innerWidth - 0.5) * 2;
      const ny = (e.clientY / window.innerHeight - 0.5) * 2;
      heroImg.style.transform = `translate3d(${(-nx * 10).toFixed(1)}px, ${(-ny * 8).toFixed(1)}px, 0) scale(1.04)`;
    };

    heroStage.addEventListener('pointermove', onMove, { passive: true });
    pointerCleanup = () => heroStage.removeEventListener('pointermove', onMove);
  }

  function syncRouteAction() {
    const actionsEl = container.querySelector('#finale-route-actions');
    if (!actionsEl) return;
    const savedCount = routeStore.count;
    actionsEl.innerHTML = `
      <span class="btn-ring-wrap" data-btn-ring="3">
        <a class="btn btn-light btn-sm" href="#/rota-olustur">
          <i data-lucide="route"></i>
          <span>Rota Oluştur</span>
          <i data-lucide="arrow-right" class="arrow-shift"></i>
        </a>
        <svg class="btn-progress-svg" aria-hidden="true">
          <rect class="btn-progress-track" pathLength="100" />
          <rect class="btn-progress-stroke" pathLength="100" />
        </svg>
      </span>
      ${
        savedCount > 0
          ? `
            <a class="btn btn-outline-light btn-sm" href="#/rota">
              <i data-lucide="bookmark"></i>
              <span>Kayıtlı Rotam (${savedCount})</span>
            </a>
          `
          : `
            <button type="button" class="btn btn-outline-light btn-sm" data-open-about>
              <i data-lucide="info"></i>
              <span>Proje Hakkında</span>
            </button>
          `
      }
    `;
    refreshIcons(actionsEl);
    requestAnimationFrame(syncBtnRingGeometry);
  }

  function syncBackgroundMode() {
    const mode = loadDevPalette().backgroundMode;
    if (mode === lastBgMode) return;
    lastBgMode = mode;
    const bgHtml = renderHomeBackgroundSvg(mode);
    const stage = container.querySelector('.tower-theater-stage');
    if (stage) {
      stage.querySelector('.home-lines-layer')?.remove();
      if (bgHtml) {
        stage.insertAdjacentHTML('afterbegin', bgHtml);
      }
    }
    const institution = container.querySelector('.institution-section');
    if (institution) {
      institution.querySelector('.home-lines-layer')?.remove();
      if (bgHtml) {
        const scrim = institution.querySelector('.institution-scrim');
        if (scrim) {
          scrim.insertAdjacentHTML('afterend', bgHtml);
        } else {
          institution.insertAdjacentHTML('afterbegin', bgHtml);
        }
      }
    }
  }

  render();
  const unsubPlaces = placesRepo.subscribe(() => {
    if (placesRepo.places.length === lastPlacesCount) return;
    if (isActive) {
      render();
    } else {
      needsPlacesRender = true;
    }
  });
  const unsubRoute = routeStore.subscribe(() => {
    syncRouteAction();
  });

  return {
    onActivate() {
      isActive = true;
      if (needsPlacesRender) {
        needsPlacesRender = false;
        render();
      } else {
        syncBackgroundMode();
        syncRouteAction();
        coverflowLayout?.();
        requestAnimationFrame(syncBtnRingGeometry);
        choreography?.resume();
      }
    },
    onDeactivate() {
      isActive = false;
      choreography?.pause();
    },
    destroy() {
      isActive = false;
      unsubPlaces();
      unsubRoute();
      choreography?.destroy();
      pointerCleanup();
      coverflowCleanup();
      ringResizeCleanup();
      revealCleanup();
    },
  };
}
