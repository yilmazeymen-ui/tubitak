/**
 * Adım Adım Çanakkale — 60fps Scroll Koreografi Motoru
 *
 * Harici kütüphane gerektirmeden her `.scroll-track` bölümünün `0..1`
 * ilerlemesini hesaplar, yumuşak `lerp` sönümlemesiyle sahne güncellemelerini
 * tek bir `requestAnimationFrame` döngüsünde çalıştırır.
 */

export function clamp01(v) {
  return v < 0 ? 0 : v > 1 ? 1 : v;
}

export function lerp(a, b, t) {
  return a + (b - a) * t;
}

export function createScrollChoreography({
  tracks = [],
  onActiveChapter = null,
  damping = 0.14,
} = {}) {
  const reducedMotion =
    typeof window !== 'undefined' &&
    window.matchMedia &&
    window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  const entries = tracks
    .filter((t) => t && t.el)
    .map((t, index) => ({
      ...t,
      index,
      current: 0,
      target: 0,
      enterCurrent: 0,
      enterTarget: 0,
    }));

  let rafId = null;
  let disposed = false;
  let paused = false;
  let lastActiveChapter = -1;

  function isDesktopMode() {
    return !reducedMotion && window.innerWidth >= 1024;
  }

  function computeTargets() {
    const vh = window.innerHeight || 800;
    let activeIdx = 0;

    for (let i = 0; i < entries.length; i++) {
      const entry = entries[i];
      const rect = entry.el.getBoundingClientRect();

      // Sticky track ilerlemesi: üst kenar 0'a geldiğinde başlar, alt kenar vh'ye geldiğinde biter
      const scrollable = Math.max(1, rect.height - vh);
      entry.target = clamp01(-rect.top / scrollable);

      // Ekrana giriş ilerlemesi: alt kenardan girip merkeze oturana kadar 0 -> 1
      entry.enterTarget = clamp01((vh - rect.top) / (vh * 0.85));

      if (rect.top <= vh * 0.42) {
        activeIdx = i;
      }
    }

    if (activeIdx !== lastActiveChapter) {
      lastActiveChapter = activeIdx;
      onActiveChapter?.(activeIdx);
    }
  }

  function step() {
    rafId = null;
    if (disposed || paused) return;

    const desktop = isDesktopMode();
    let needsMore = false;

    for (const entry of entries) {
      if (!desktop) {
        entry.current = entry.target;
        entry.enterCurrent = entry.enterTarget;
        entry.onUpdate?.({
          progress: entry.current,
          enter: entry.enterCurrent,
          desktop: false,
        });
        continue;
      }

      entry.current += (entry.target - entry.current) * damping;
      entry.enterCurrent += (entry.enterTarget - entry.enterCurrent) * damping;

      if (
        Math.abs(entry.target - entry.current) > 0.0008 ||
        Math.abs(entry.enterTarget - entry.enterCurrent) > 0.0008
      ) {
        needsMore = true;
      } else {
        entry.current = entry.target;
        entry.enterCurrent = entry.enterTarget;
      }

      entry.onUpdate?.({
        progress: entry.current,
        enter: entry.enterCurrent,
        desktop: true,
      });
    }

    if (needsMore && !disposed && !paused) {
      rafId = requestAnimationFrame(step);
    }
  }

  function snap() {
    if (disposed) return;
    computeTargets();
    const desktop = isDesktopMode();
    for (const entry of entries) {
      entry.current = entry.target;
      entry.enterCurrent = entry.enterTarget;
      entry.onUpdate?.({
        progress: entry.current,
        enter: entry.enterCurrent,
        desktop,
      });
    }
  }

  function schedule() {
    if (disposed || paused) return;
    computeTargets();
    if (rafId === null) {
      rafId = requestAnimationFrame(step);
    }
  }

  // İlk konumda anında uygula (sıfır sıçrama)
  snap();

  window.addEventListener('scroll', schedule, { passive: true });
  window.addEventListener('resize', schedule, { passive: true });

  return {
    refresh: schedule,
    snap,
    pause() {
      paused = true;
      if (rafId !== null) {
        cancelAnimationFrame(rafId);
        rafId = null;
      }
    },
    resume() {
      if (disposed) return;
      paused = false;
      snap();
    },
    destroy() {
      disposed = true;
      paused = true;
      window.removeEventListener('scroll', schedule);
      window.removeEventListener('resize', schedule);
      if (rafId !== null) {
        cancelAnimationFrame(rafId);
        rafId = null;
      }
    },
  };
}
