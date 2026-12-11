/**
 * Çanakkale Atlası — Backend API & Veri Katmanı
 *
 * Mevcut ASP.NET Core backend endpointlerini salt okunur kullanır:
 * - GET /api/places
 * - GET /api/places/{id}
 */

const DEFAULT_API_BASE = 'https://api.adimadimcanakkale.com.tr';

export function getApiBaseUrl() {
  const params = new URLSearchParams(window.location.search);
  const queryOverride = params.get('api')?.trim();
  if (queryOverride) return queryOverride.replace(/\/+$/, '');

  if (typeof window.CANAKKALE_API_BASE === 'string' && window.CANAKKALE_API_BASE.trim()) {
    return window.CANAKKALE_API_BASE.trim().replace(/\/+$/, '');
  }

  // Yerel geliştirmede `serve.py` same-origin `/api` proxy'si kullanılıyorsa boş taban URL döner.
  const host = window.location.hostname;
  if (host === 'localhost' || host === '127.0.0.1') {
    return '';
  }

  return DEFAULT_API_BASE;
}

const CATEGORY_LABELS = {
  mosque: 'Camiler',
  churchSynagogue: 'Kilise & Sinagog',
  stateBuilding: 'Devlet Yapıları',
  civilStructure: 'Sivil Yapılar',
  castle: 'Kale & Savunma',
  bazaar: 'Çarşı & Ticaret',
  cemetery: 'Mezarlık & Türbeler',
  monument: 'Anıt & Meydan',
};

const ERA_LABELS = {
  antiquity: 'Antik Çağ Mirası',
  ottoman: 'Osmanlı Dönemi',
  republic: 'Cumhuriyet & Savaş Tarihi',
};

export function normalizeCategoryKey(raw) {
  const value = String(raw || '').trim();
  const lower = value.toLowerCase();
  for (const key of Object.keys(CATEGORY_LABELS)) {
    if (key.toLowerCase() === lower) return key;
  }
  if (['cami', 'camii', 'camiler'].includes(lower)) return 'mosque';
  if (['church', 'synagogue', 'kilise', 'kiliseler', 'sinagog'].includes(lower)) return 'churchSynagogue';
  if (['state', 'government', 'publicbuilding', 'devlet'].includes(lower)) return 'stateBuilding';
  if (['civil', 'mansion', 'konak', 'sivil'].includes(lower)) return 'civilStructure';
  if (['fortress', 'kale'].includes(lower)) return 'castle';
  if (['market', 'trade', 'carsi'].includes(lower)) return 'bazaar';
  if (['tomb', 'turbe', 'shrine', 'mezarlik'].includes(lower)) return 'cemetery';
  if (['clocktower', 'square', 'anit', 'meydan'].includes(lower)) return 'monument';
  return value || 'monument';
}

export function getCategoryLabel(key) {
  return CATEGORY_LABELS[key] || key;
}

export function normalizeEraKey(raw) {
  const lower = String(raw || '').trim().toLowerCase();
  if (lower === 'antiquity') return 'antiquity';
  if (lower === 'republic') return 'republic';
  if (lower === 'ottoman') return 'ottoman';
  return raw ? String(raw).trim() : '';
}

export function getEraLabel(key) {
  return ERA_LABELS[key] || key;
}

export function resolveMediaUrl(assetPath) {
  const trimmed = String(assetPath || '').trim();
  if (!trimmed) return '';
  if (
    trimmed.startsWith('http://') ||
    trimmed.startsWith('https://') ||
    trimmed.startsWith('data:image/')
  ) {
    return trimmed;
  }
  if (trimmed.startsWith('/uploads/')) {
    return `${getApiBaseUrl()}${trimmed}`;
  }
  if (trimmed.startsWith('assets/')) {
    return `./${trimmed}`;
  }
  return trimmed;
}

export function stripPeriodTag(caption) {
  return String(caption || '')
    .replace(/^\s*(?:\[(?:eski|arşiv|arsiv|yeni|günümüz|gunumuz|güncel|guncel)\]|\((?:eski|arşiv|arsiv|yeni|günümüz|gunumuz|güncel|guncel)\)|(?:eski|yeni|günümüz|gunumuz)\s*:)\s*/i, '')
    .trim();
}

function normalizePlace(dto) {
  const categoryKey = normalizeCategoryKey(dto.category);
  const eraKey = normalizeEraKey(dto.era);
  const photos = Array.isArray(dto.photos)
    ? dto.photos
        .filter((p) => p && p.assetPath)
        .map((p) => ({
          url: resolveMediaUrl(p.assetPath),
          caption: stripPeriodTag(p.caption),
        }))
    : [];

  const videos = Array.isArray(dto.videos)
    ? dto.videos
        .filter((v) => v && v.videoUrl)
        .map((v) => ({
          id: v.id,
          title: v.title || '',
          url: resolveMediaUrl(v.videoUrl),
          caption: v.caption || '',
        }))
    : [];

  const sources = Array.isArray(dto.sources)
    ? dto.sources.map((s) => String(s).trim()).filter(Boolean)
    : [];

  return {
    id: String(dto.id),
    stopNumber: Number(dto.stopNumber) || 0,
    name: String(dto.name || '').trim(),
    subtitle: String(dto.subtitle || '').trim(),
    categoryKey,
    categoryLabel: getCategoryLabel(categoryKey),
    eraKey,
    eraLabel: getEraLabel(eraKey),
    yearLabel: String(dto.yearLabel || '').trim(),
    lat: Number(dto.latitude),
    lng: Number(dto.longitude),
    photos,
    videos,
    summary: String(dto.summary || '').trim(),
    history: String(dto.history || '').trim(),
    culturalNote: String(dto.culturalNote || '').trim(),
    address: String(dto.address || '').trim(),
    cityName: String(dto.cityName || '').trim(),
    sources,
    arAudioTrack: dto.arAudioTrack
      ? {
          title: dto.arAudioTrack.title || 'Sesli Rehber',
          url: resolveMediaUrl(dto.arAudioTrack.audioUrl || ''),
        }
      : null,
  };
}

export function normalizeTr(text) {
  return String(text || '')
    .replace(/İ/g, 'i')
    .replace(/I/g, 'ı')
    .replace(/Ğ/g, 'ğ')
    .replace(/Ü/g, 'ü')
    .replace(/Ş/g, 'ş')
    .replace(/Ö/g, 'ö')
    .replace(/Ç/g, 'ç')
    .toLowerCase();
}

export function haversineMeters(lat1, lng1, lat2, lng2) {
  const R = 6371000;
  const toRad = (deg) => (deg * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) ** 2;
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

export function formatShortDistance(meters) {
  if (!Number.isFinite(meters) || meters < 0) return '';
  if (meters < 1000) return `${Math.round(meters)} m`;
  return `${(meters / 1000).toFixed(1)} km`;
}

/** Merkezi durak deposu — tekrar API çağrılarını önler */
class PlacesRepository {
  constructor() {
    this.places = [];
    this.loading = false;
    this.loaded = false;
    this.error = null;
    this._inFlight = null;
    this._listeners = new Set();
  }

  subscribe(fn) {
    this._listeners.add(fn);
    return () => this._listeners.delete(fn);
  }

  _emit() {
    for (const fn of this._listeners) fn(this);
  }

  async ensureLoaded() {
    if (this.loaded && this.places.length > 0) return this.places;
    return this.load();
  }

  async load(force = false) {
    if (!force && this._inFlight) return this._inFlight;

    this.loading = true;
    this.error = null;
    this._emit();

    const controller = new AbortController();
    const timeoutId = setTimeout(() => controller.abort(), 12000);

    this._inFlight = fetch(`${getApiBaseUrl()}/api/places`, {
      headers: { Accept: 'application/json' },
      signal: controller.signal,
    })
      .then(async (res) => {
        if (!res.ok) {
          throw new Error(`Sunucudan beklenmeyen yanıt alındı (HTTP ${res.status}).`);
        }
        const data = await res.json();
        if (!Array.isArray(data)) {
          throw new Error('Sunucu yanıt formatı geçersiz.');
        }
        this.places = data
          .map(normalizePlace)
          .filter((p) => Number.isFinite(p.lat) && Number.isFinite(p.lng))
          .sort((a, b) => a.stopNumber - b.stopNumber);
        this.loaded = true;
        this.error = null;
        return this.places;
      })
      .catch((err) => {
        this.error =
          err.name === 'AbortError'
            ? 'Sunucuya bağlanırken zaman aşımı oluştu. Lütfen tekrar deneyin.'
            : err.message || 'Durak verileri yüklenemedi.';
        return this.places;
      })
      .finally(() => {
        clearTimeout(timeoutId);
        this.loading = false;
        this._inFlight = null;
        this._emit();
      });

    return this._inFlight;
  }

  findById(id) {
    return this.places.find((p) => p.id === id) || null;
  }

  getAvailableCategories() {
    const map = new Map();
    for (const p of this.places) {
      if (!map.has(p.categoryKey)) {
        map.set(p.categoryKey, p.categoryLabel);
      }
    }
    return Array.from(map.entries()).map(([key, label]) => ({ key, label }));
  }

  getAvailableEras() {
    const map = new Map();
    for (const p of this.places) {
      if (p.eraKey && !map.has(p.eraKey)) {
        map.set(p.eraKey, p.eraLabel);
      }
    }
    return Array.from(map.entries()).map(([key, label]) => ({ key, label }));
  }

  filter({ query = '', category = '', era = '' } = {}) {
    const q = normalizeTr(query.trim());
    return this.places.filter((p) => {
      if (category && p.categoryKey !== category) return false;
      if (era && p.eraKey !== era) return false;
      if (q) {
        const hay = normalizeTr(
          `${p.name} ${p.subtitle} ${p.categoryLabel} ${p.eraLabel} ${p.address} ${p.summary}`
        );
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }

  getNearby(origin, limit = 3) {
    return this.places
      .filter((p) => p.id !== origin.id)
      .map((p) => ({
        place: p,
        distanceMeters: haversineMeters(origin.lat, origin.lng, p.lat, p.lng),
      }))
      .sort((a, b) => a.distanceMeters - b.distanceMeters)
      .slice(0, limit);
  }
}

export const placesRepo = new PlacesRepository();
