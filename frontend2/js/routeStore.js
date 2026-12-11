/**
 * Çanakkale Atlası — Kişisel Rota Deposu (localStorage)
 *
 * Backend'de sunucu tarafı rota kayıt endpointi bulunmadığından rota listesi
 * ve başlığı tarayıcı localStorage üzerinde kalıcı olarak tutulur.
 */

const STORAGE_KEY = 'canakkale_atlasi_route_v1';
const DEFAULT_TITLE = 'Çanakkale Gezi Rotam';

class RouteStore {
  constructor() {
    this.ids = [];
    this.title = DEFAULT_TITLE;
    this._listeners = new Set();
    this._load();
  }

  _load() {
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      if (!raw) return;
      const parsed = JSON.parse(raw);
      if (Array.isArray(parsed.ids)) {
        this.ids = parsed.ids.filter((id) => typeof id === 'string' && id.trim());
      }
      if (typeof parsed.title === 'string' && parsed.title.trim()) {
        this.title = parsed.title.trim();
      }
    } catch {
      this.ids = [];
      this.title = DEFAULT_TITLE;
    }
  }

  _save() {
    try {
      localStorage.setItem(
        STORAGE_KEY,
        JSON.stringify({ ids: this.ids, title: this.title })
      );
    } catch {
      // Depolama erişim kısıtı varsa sessizce devam et.
    }
  }

  subscribe(fn) {
    this._listeners.add(fn);
    return () => this._listeners.delete(fn);
  }

  _emit() {
    this._save();
    for (const fn of this._listeners) fn(this);
  }

  get count() {
    return this.ids.length;
  }

  contains(id) {
    return this.ids.includes(id);
  }

  indexOf(id) {
    return this.ids.indexOf(id);
  }

  add(id) {
    if (this.ids.includes(id)) return false;
    this.ids = [...this.ids, id];
    this._emit();
    return true;
  }

  remove(id) {
    if (!this.ids.includes(id)) return false;
    this.ids = this.ids.filter((item) => item !== id);
    this._emit();
    return true;
  }

  toggle(id) {
    if (this.contains(id)) {
      this.remove(id);
      return false;
    }
    this.add(id);
    return true;
  }

  moveUp(index) {
    if (index <= 0 || index >= this.ids.length) return;
    const next = [...this.ids];
    [next[index - 1], next[index]] = [next[index], next[index - 1]];
    this.ids = next;
    this._emit();
  }

  moveDown(index) {
    if (index < 0 || index >= this.ids.length - 1) return;
    const next = [...this.ids];
    [next[index], next[index + 1]] = [next[index + 1], next[index]];
    this.ids = next;
    this._emit();
  }

  reorder(fromIndex, toIndex) {
    if (
      fromIndex === toIndex ||
      fromIndex < 0 ||
      toIndex < 0 ||
      fromIndex >= this.ids.length ||
      toIndex >= this.ids.length
    ) {
      return;
    }
    const next = [...this.ids];
    const [moved] = next.splice(fromIndex, 1);
    next.splice(toIndex, 0, moved);
    this.ids = next;
    this._emit();
  }

  setTitle(value) {
    const clean = String(value || '').trim() || DEFAULT_TITLE;
    if (clean === this.title) return;
    this.title = clean;
    this._emit();
  }

  clear() {
    if (this.ids.length === 0) return;
    this.ids = [];
    this._emit();
  }

  resolveStops(allPlaces) {
    const byId = new Map(allPlaces.map((p) => [p.id, p]));
    return this.ids.map((id) => byId.get(id)).filter(Boolean);
  }
}

export const routeStore = new RouteStore();
