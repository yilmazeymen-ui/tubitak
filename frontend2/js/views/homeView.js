/**
 * 1. Ana Sayfa — Scroll-Koreografili İnteraktif Deneyim (Adım Adım Çanakkale)
 *
 * 4 Bölüm:
 * - Bölüm 1: Sabitli Sinematik Hero & Portal Geçişi
 * - Bölüm 2: Kaydırmayla Yatay Akan Durak Galerisi (kart ölçekleme + iç parallax)
 * - Bölüm 3: Sabitli 3 Adımlı Hikâye Sahnesi (maskeli görsel geçişleri)
 * - Bölüm 4: Büyüyen Çanakkale Final Sahnesi
 */

import { placesRepo } from '../api.js';
import { clamp01, createScrollChoreography, lerp } from '../scrollChoreography.js';
import {
  esc,
  refreshIcons,
  renderErrorState,
  renderLoadingState,
  renderPlaceImage,
} from '../ui.js';

export function mountHomeView(container) {
  let choreography = null;
  let pointerCleanup = () => {};

  function render() {
    choreography?.destroy();
    choreography = null;
    pointerCleanup();

    const totalPlaces = placesRepo.places.length;
    const galleryPlaces = placesRepo.places.slice(0, 6);

    let galleryContentHtml = '';
    if (placesRepo.loading && totalPlaces === 0) {
      galleryContentHtml = `<div class="container">${renderLoadingState()}</div>`;
    } else if (placesRepo.error && totalPlaces === 0) {
      galleryContentHtml = `<div class="container">${renderErrorState(placesRepo.error)}</div>`;
    } else if (galleryPlaces.length > 0) {
      galleryContentHtml = `
        <div class="gallery-viewport">
          <div id="gallery-rail" class="gallery-rail">
            ${galleryPlaces
              .map((place, idx) => {
                const photo = place.photos[0] || null;
                return `
                  <a
                    class="gallery-card"
                    data-gallery-card="${idx}"
                    href="#/durak/${encodeURIComponent(place.id)}"
                  >
                    <div class="gallery-card-media">
                      <div class="gallery-card-img-wrap" data-gallery-img="${idx}">
                        ${renderPlaceImage(photo, place.name)}
                      </div>
                      <span class="gallery-card-index">${String(idx + 1).padStart(2, '0')}</span>
                    </div>
                    <div class="gallery-card-body">
                      <div>
                        <div class="showcase-cat">${esc(place.categoryLabel)}</div>
                        <h3 class="gallery-card-title">${esc(place.name)}</h3>
                        <p class="gallery-card-desc">${esc(place.summary || place.subtitle)}</p>
                      </div>
                      <span class="showcase-arrow" aria-hidden="true">
                        <i data-lucide="arrow-up-right" style="width:18px;height:18px;"></i>
                      </span>
                    </div>
                  </a>
                `;
              })
              .join('')}
          </div>
        </div>
      `;
    }

    container.innerHTML = `
      <!-- Sağ Kenar Bölüm Takip Göstergesi (Desktop) -->
      <nav class="chapter-rail" aria-label="Sayfa bölümleri">
        <button type="button" class="chapter-dot is-active" data-jump-chapter="chapter-hero" title="01 Giriş">
          <span>01</span>
        </button>
        <button type="button" class="chapter-dot" data-jump-chapter="chapter-gallery" title="02 Duraklar">
          <span>02</span>
        </button>
        <button type="button" class="chapter-dot" data-jump-chapter="chapter-story" title="03 Deneyim">
          <span>03</span>
        </button>
        <button type="button" class="chapter-dot" data-jump-chapter="chapter-finale" title="04 Başla">
          <span>04</span>
        </button>
      </nav>

      <!-- BÖLÜM 1: Sabitli Sinematik Hero & Portal Kapanışı -->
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
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </section>

      <!-- BÖLÜM 2: Kaydırmayla Yatay Akan Durak Galerisi -->
      <section id="chapter-gallery" class="scroll-track gallery-scroll-track" aria-labelledby="gallery-heading">
        <div class="sticky-stage gallery-sticky-stage">
          <div class="container gallery-stage-head">
            <div>
              <span class="eyebrow">ÇANAKKALE DURAKLARI</span>
              <h2 id="gallery-heading" class="heading-section" style="margin-top:8px;">
                Şehrin öne çıkan noktaları
              </h2>
            </div>
            <div class="gallery-head-right">
              ${
                galleryPlaces.length > 0
                  ? `<span id="gallery-counter" class="gallery-counter">01 / ${String(galleryPlaces.length).padStart(2, '0')}</span>`
                  : ''
              }
              <a class="text-link" href="#/harita">
                <span>Tüm duraklar${totalPlaces > 0 ? ` (${totalPlaces})` : ''}</span>
                <i data-lucide="arrow-right"></i>
              </a>
            </div>
          </div>

          ${galleryContentHtml}

          ${
            galleryPlaces.length > 0
              ? `
                <div class="container gallery-progress-wrap">
                  <div class="gallery-progress-track">
                    <div id="gallery-progress-fill" class="gallery-progress-fill"></div>
                  </div>
                </div>
              `
              : ''
          }
        </div>
      </section>

      <!-- BÖLÜM 3: Sabitli 3 Adımlı İnteraktif Hikâye Sahnesi -->
      <section id="chapter-story" class="scroll-track story-scroll-track" aria-labelledby="story-heading">
        <div class="sticky-stage story-sticky-stage">
          <div class="container story-grid">
            <!-- Sol: Maskeli Geçişli Görsel Sahne -->
            <div class="story-visual-stage" aria-hidden="true">
              <div class="story-layer is-base" data-story-layer="0">
                <img src="./assets/images/cimenlik_kalesi/1.jpg" alt="Çimenlik Kalesi ve Çanakkale haritası">
                <div class="story-layer-scrim"></div>
                <div class="story-float-badge">
                  <i data-lucide="map"></i>
                  <span>${totalPlaces > 0 ? `${totalPlaces} onaylı durak` : 'Etkileşimli Harita'}</span>
                </div>
              </div>

              <div class="story-layer" data-story-layer="1">
                <img src="./assets/images/truva_ati/1.jpg" alt="Çanakkale Truva Atı ve sahil şeridi">
                <div class="story-layer-scrim"></div>
                <div class="story-float-badge">
                  <i data-lucide="locate-fixed"></i>
                  <span>Konumuna en yakın duraklar</span>
                </div>
              </div>

              <div class="story-layer" data-story-layer="2">
                <img src="./assets/images/saat_kulesi/2.jpg" alt="Çanakkale Saat Kulesi yürüyüş rotası">
                <div class="story-layer-scrim"></div>
                <div class="story-float-badge">
                  <i data-lucide="route"></i>
                  <span>Gerçek yürüyüş rotası</span>
                </div>
              </div>
            </div>

            <!-- Sağ: Aktifleşen 3 Hikâye Adımı -->
            <div class="story-steps-col">
              <div style="margin-bottom:28px;">
                <span class="eyebrow">ETKİLEŞİMLİ DENEYİM</span>
                <h2 id="story-heading" class="heading-section" style="margin-top:8px;">
                  Keşfetmenin üç yolu
                </h2>
              </div>

              <div class="story-steps-list">
                <div class="story-step is-active" data-story-step="0">
                  <div class="story-step-line"><span></span></div>
                  <div class="story-step-body">
                    <span class="story-step-num">01</span>
                    <h3>Etkileşimli Harita</h3>
                    <p>Çanakkale'nin tüm tarihî duraklarını harita üzerinde ara, kategoriye göre filtrele ve detaylarını incele.</p>
                    <a class="story-step-cta" href="#/harita">
                      <span>Haritayı Aç</span>
                      <i data-lucide="arrow-right"></i>
                    </a>
                  </div>
                </div>

                <div class="story-step" data-story-step="1">
                  <div class="story-step-line"><span></span></div>
                  <div class="story-step-body">
                    <span class="story-step-num">02</span>
                    <h3>Çevremi Keşfet</h3>
                    <p>Bulunduğun konuma en yakın tarihî noktaları gerçek mesafe ve tahmini yürüyüş süresiyle sırayla gör.</p>
                    <a class="story-step-cta" href="#/cevremi-kesfet">
                      <span>Yakınımdakileri Gör</span>
                      <i data-lucide="arrow-right"></i>
                    </a>
                  </div>
                </div>

                <div class="story-step" data-story-step="2">
                  <div class="story-step-line"><span></span></div>
                  <div class="story-step-body">
                    <span class="story-step-num">03</span>
                    <h3>Kişisel Gezi Rotası</h3>
                    <p>Beğendiğin durakları listene ekle, sırasını sürükleyerek düzenle ve gerçek yaya yolları üzerinde planını çıkar.</p>
                    <a class="story-step-cta" href="#/rota-olustur">
                      <span>Rota Oluştur</span>
                      <i data-lucide="arrow-right"></i>
                    </a>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </section>

      <!-- BÖLÜM 4: Büyüyen Final Sahnesi -->
      <section id="chapter-finale" class="finale-section" aria-labelledby="finale-heading">
        <div class="container">
          <div id="finale-portal" class="finale-portal">
            <img
              class="finale-portal-bg"
              src="./assets/images/aynali_carsi/1.jpg"
              alt="Çanakkale Aynalı Çarşı"
            >
            <div class="finale-portal-scrim" aria-hidden="true"></div>
            <div class="finale-portal-body">
              <span class="eyebrow">YOLCULUĞA HAZIR MISIN?</span>
              <h2 id="finale-heading" class="finale-headline">
                Kendi Çanakkale <span class="serif-accent">rotanı</span> çiz.
              </h2>
              <p class="finale-desc">
                İster haritada özgürce dolaş, ister çevrendeki en yakın durakla hemen yürüyüşe başla.
              </p>
              <div class="hero-actions" style="justify-content:center;">
                <a class="btn btn-light" href="#/harita">
                  <i data-lucide="map"></i>
                  <span>Haritayı Keşfet</span>
                  <i data-lucide="arrow-right" class="arrow-shift"></i>
                </a>
                <a class="btn btn-outline-light" href="#/rota-olustur">
                  <i data-lucide="route"></i>
                  <span>Rota Oluştur</span>
                </a>
              </div>
            </div>
          </div>
        </div>
      </section>
    `;

    refreshIcons(container);
    setupChoreography(galleryPlaces.length);
    setupPointerParallax();
    bindChapterNav();
  }

  function setupChoreography(galleryCount) {
    const heroTrack = container.querySelector('#chapter-hero');
    const heroFrame = container.querySelector('#hero-portal-frame');
    const heroBg = container.querySelector('#hero-parallax-layer');
    const heroCopy = container.querySelector('#hero-copy-layer');

    const galleryTrack = container.querySelector('#chapter-gallery');
    const galleryRail = container.querySelector('#gallery-rail');
    const galleryFill = container.querySelector('#gallery-progress-fill');
    const galleryCounter = container.querySelector('#gallery-counter');
    const galleryCards = Array.from(container.querySelectorAll('[data-gallery-card]'));
    const galleryImgs = Array.from(container.querySelectorAll('[data-gallery-img]'));

    const storyTrack = container.querySelector('#chapter-story');
    const storyLayers = Array.from(container.querySelectorAll('[data-story-layer]'));
    const storySteps = Array.from(container.querySelectorAll('[data-story-step]'));

    const finaleTrack = container.querySelector('#chapter-finale');
    const finalePortal = container.querySelector('#finale-portal');
    const chapterDots = Array.from(container.querySelectorAll('.chapter-dot'));

    choreography = createScrollChoreography({
      onActiveChapter(idx) {
        chapterDots.forEach((dot, i) => dot.classList.toggle('is-active', i === idx));
      },
      tracks: [
        // 1. Hero: Takılma olmadan anında iner; görsel daha yavaş parallax ile kayar, yazılar yukarı silinir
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

            heroBg.style.transform = `translate3d(0, ${(y * 0.42).toFixed(1)}px, 0)`;
            heroCopy.style.transform = `translate3d(0, ${(-p * 56).toFixed(1)}px, 0)`;
            heroCopy.style.opacity = clamp01(1 - p * 1.25).toFixed(3);
          },
        },

        // 2. Yatay Kayan Durak Galerisi
        {
          el: galleryTrack,
          onUpdate({ progress, desktop }) {
            if (!galleryRail || galleryCount === 0) return;
            if (!desktop) {
              galleryRail.style.transform = '';
              galleryCards.forEach((c) => {
                c.style.transform = '';
                c.style.opacity = '';
              });
              galleryImgs.forEach((img) => {
                img.style.transform = '';
              });
              return;
            }

            const viewportW = galleryRail.parentElement?.clientWidth || window.innerWidth;
            const maxShift = Math.max(0, galleryRail.scrollWidth - viewportW + 80);
            const shiftX = -progress * maxShift;
            galleryRail.style.transform = `translate3d(${shiftX.toFixed(1)}px, 0, 0)`;

            if (galleryFill) {
              galleryFill.style.transform = `scaleX(${Math.max(0.06, progress).toFixed(4)})`;
            }

            const activeCardIdx = Math.min(
              galleryCount - 1,
              Math.round(progress * (galleryCount - 1))
            );
            if (galleryCounter) {
              galleryCounter.textContent =
                `${String(activeCardIdx + 1).padStart(2, '0')} / ${String(galleryCount).padStart(2, '0')}`;
            }

            // Kart ölçekleme ve iç görsel karşı-parallax
            const stepPos = progress * Math.max(1, galleryCount - 1);
            galleryCards.forEach((card, i) => {
              const dist = Math.abs(i - stepPos);
              const focus = clamp01(1 - dist * 0.55);
              const cardScale = lerp(0.92, 1.0, focus);
              const cardOpacity = lerp(0.68, 1.0, focus);
              card.style.transform = `scale(${cardScale.toFixed(4)})`;
              card.style.opacity = cardOpacity.toFixed(3);

              const imgWrap = galleryImgs[i];
              if (imgWrap) {
                const imgShift = Math.max(-24, Math.min(24, (i - stepPos) * 16));
                imgWrap.style.transform = `translate3d(${imgShift.toFixed(1)}px, 0, 0) scale(1.1)`;
              }
            });
          },
        },

        // 3. Sabitli 3 Adımlı Maskeli Hikâye Sahnesi
        {
          el: storyTrack,
          onUpdate({ progress, desktop }) {
            if (!storyLayers.length || !storySteps.length) return;
            if (!desktop) {
              storyLayers.forEach((layer, i) => {
                layer.style.clipPath = i === 0 ? 'inset(0% 0 0 0)' : 'inset(100% 0 0 0)';
                layer.style.transform = '';
              });
              storySteps.forEach((s) => s.classList.add('is-active'));
              return;
            }

            // 0..0.5 -> katman 1 açılır, 0.5..1.0 -> katman 2 açılır
            const p1 = clamp01((progress - 0.12) / 0.36);
            const p2 = clamp01((progress - 0.54) / 0.36);

            if (storyLayers[0]) {
              const s0 = lerp(1.0, 1.07, p1);
              storyLayers[0].style.transform = `scale(${s0.toFixed(4)})`;
            }
            if (storyLayers[1]) {
              const inset1 = lerp(100, 0, p1);
              const s1 = lerp(1.08, 1.0, p1);
              storyLayers[1].style.clipPath = `inset(${inset1.toFixed(2)}% 0 0 0)`;
              storyLayers[1].style.transform = `scale(${s1.toFixed(4)})`;
            }
            if (storyLayers[2]) {
              const inset2 = lerp(100, 0, p2);
              const s2 = lerp(1.08, 1.0, p2);
              storyLayers[2].style.clipPath = `inset(${inset2.toFixed(2)}% 0 0 0)`;
              storyLayers[2].style.transform = `scale(${s2.toFixed(4)})`;
            }

            const activeStep = progress < 0.34 ? 0 : progress < 0.68 ? 1 : 2;
            storySteps.forEach((stepEl, i) => {
              stepEl.classList.toggle('is-active', i === activeStep);
            });
          },
        },

        // 4. Büyüyen Final Sahnesi
        {
          el: finaleTrack,
          onUpdate({ enter, desktop }) {
            if (!finalePortal) return;
            if (!desktop) {
              finalePortal.style.transform = '';
              return;
            }
            const scale = lerp(0.88, 1.0, enter);
            const radius = lerp(30, 18, enter);
            finalePortal.style.transform = `scale(${scale.toFixed(4)})`;
            finalePortal.style.borderRadius = `${radius.toFixed(1)}px`;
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

  function bindChapterNav() {
    container.querySelectorAll('[data-jump-chapter]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const targetId = btn.getAttribute('data-jump-chapter');
        const targetEl = container.querySelector(`#${targetId}`);
        targetEl?.scrollIntoView({ behavior: 'smooth', block: 'start' });
      });
    });

    // Hikâye adımlarına tıklanınca ilgili scroll noktasına yumuşak geçiş
    const storyTrack = container.querySelector('#chapter-story');
    container.querySelectorAll('[data-story-step]').forEach((stepEl) => {
      stepEl.addEventListener('click', (e) => {
        if (e.target.closest('a')) return;
        if (!storyTrack || window.innerWidth < 1024) return;
        const idx = Number(stepEl.getAttribute('data-story-step')) || 0;
        const rect = storyTrack.getBoundingClientRect();
        const trackTop = window.scrollY + rect.top;
        const scrollable = Math.max(1, rect.height - window.innerHeight);
        const ratios = [0.05, 0.5, 0.94];
        window.scrollTo({
          top: trackTop + scrollable * ratios[idx],
          behavior: 'smooth',
        });
      });
    });
  }

  render();
  const unsubPlaces = placesRepo.subscribe(() => render());

  return () => {
    unsubPlaces();
    choreography?.destroy();
    pointerCleanup();
  };
}
