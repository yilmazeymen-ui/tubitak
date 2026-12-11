/**
 * Tema Yöneticisi (Aydınlık / Karanlık) — localStorage kalıcılığı ve akıcı geçiş animasyonu
 */

const STORAGE_KEY = 'adim_adim_theme_v1';

function getStoredTheme() {
  try {
    const val = localStorage.getItem(STORAGE_KEY);
    if (val === 'light' || val === 'dark') return val;
  } catch {}
  return null;
}

function getSystemTheme() {
  if (typeof window !== 'undefined' && window.matchMedia) {
    return window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';
  }
  return 'light';
}

function prefersReducedMotion() {
  return (
    typeof window !== 'undefined' &&
    window.matchMedia &&
    window.matchMedia('(prefers-reduced-motion: reduce)').matches
  );
}

class ThemeStore {
  constructor() {
    this._listeners = new Set();
    this._transitionTimer = null;
    this._theme = document.documentElement.dataset.theme || getStoredTheme() || getSystemTheme();
    this._applyToDom(this._theme);

    if (typeof window !== 'undefined' && window.matchMedia) {
      const mq = window.matchMedia('(prefers-color-scheme: dark)');
      mq.addEventListener?.('change', (e) => {
        if (!getStoredTheme()) {
          this._commit(e.matches ? 'dark' : 'light', false);
        }
      });
    }
  }

  get current() {
    return this._theme;
  }

  get isDark() {
    return this._theme === 'dark';
  }

  subscribe(fn) {
    this._listeners.add(fn);
    return () => this._listeners.delete(fn);
  }

  toggle(originEl = null) {
    this.set(this.isDark ? 'light' : 'dark', originEl);
  }

  set(nextTheme, originEl = null) {
    if (nextTheme !== 'light' && nextTheme !== 'dark') return;
    if (nextTheme === this._theme) return;

    const persist = true;
    const reduced = prefersReducedMotion();

    if (!reduced && typeof document.startViewTransition === 'function') {
      const { x, y } = this._getOriginPoint(originEl);
      const maxRadius = Math.hypot(
        Math.max(x, window.innerWidth - x),
        Math.max(y, window.innerHeight - y)
      );

      document.documentElement.classList.add('theme-vt-active');

      const transition = document.startViewTransition(() => {
        this._commit(nextTheme, persist);
      });

      transition.ready
        .then(() => {
          document.documentElement.animate(
            {
              clipPath: [
                `circle(0px at ${x}px ${y}px)`,
                `circle(${maxRadius}px at ${x}px ${y}px)`,
              ],
            },
            {
              duration: 520,
              easing: 'cubic-bezier(0.22, 1, 0.36, 1)',
              pseudoElement: '::view-transition-new(root)',
            }
          );
        })
        .catch(() => {});

      transition.finished.finally(() => {
        document.documentElement.classList.remove('theme-vt-active');
      });
      return;
    }

    if (!reduced) {
      clearTimeout(this._transitionTimer);
      document.documentElement.classList.add('theme-transitioning');
      this._commit(nextTheme, persist);
      this._transitionTimer = setTimeout(() => {
        document.documentElement.classList.remove('theme-transitioning');
      }, 460);
    } else {
      this._commit(nextTheme, persist);
    }
  }

  _getOriginPoint(originEl) {
    if (originEl && typeof originEl.getBoundingClientRect === 'function') {
      const rect = originEl.getBoundingClientRect();
      if (rect.width > 0 && rect.height > 0) {
        return {
          x: Math.round(rect.left + rect.width / 2),
          y: Math.round(rect.top + rect.height / 2),
        };
      }
    }
    return {
      x: Math.round(window.innerWidth - 48),
      y: 37,
    };
  }

  _applyToDom(theme) {
    document.documentElement.dataset.theme = theme;
    document.documentElement.style.colorScheme = theme;
  }

  _commit(nextTheme, persist) {
    this._theme = nextTheme;
    this._applyToDom(nextTheme);
    if (persist) {
      try {
        localStorage.setItem(STORAGE_KEY, nextTheme);
      } catch {}
    }
    for (const fn of this._listeners) {
      try {
        fn(this._theme);
      } catch {}
    }
  }
}

export const themeStore = new ThemeStore();
