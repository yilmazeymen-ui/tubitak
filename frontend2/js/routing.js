/**
 * OpenStreetMap / OSRM gerçek yaya yürüyüş rotası servisi.
 *
 * Yalnızca yönlendirme servisi gerçek yol geometrisi döndürdüğünde
 * `isStreetSnapped: true` ile rota çizgisi, mesafe ve süre bilgisi döner.
 * Servis erişilemezse düz çizgiyi gerçek yol gibi göstermez.
 */

const ROUTING_SERVERS = [
  'https://routing.openstreetmap.de/routed-foot/route/v1/foot',
  'https://router.project-osrm.org/route/v1/foot',
];

const routeCache = new Map();

function buildKey(stops) {
  return stops.map((s) => `${s.lat.toFixed(5)},${s.lng.toFixed(5)}`).join(';');
}

export async function fetchWalkingRoute(stops) {
  if (!Array.isArray(stops) || stops.length < 2) {
    return { isStreetSnapped: false, latLngs: [], distanceMeters: 0, durationSeconds: 0 };
  }

  const key = buildKey(stops);
  if (routeCache.has(key)) {
    return routeCache.get(key);
  }

  const coordPath = stops.map((s) => `${s.lng},${s.lat}`).join(';');

  for (const baseUrl of ROUTING_SERVERS) {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 9000);
    try {
      const url = `${baseUrl}/${coordPath}?overview=full&geometries=geojson&steps=false`;
      const res = await fetch(url, {
        headers: { Accept: 'application/json' },
        signal: controller.signal,
      });
      clearTimeout(timer);
      if (!res.ok) continue;

      const data = await res.json();
      if (data?.code !== 'Ok' || !Array.isArray(data.routes) || !data.routes.length) {
        continue;
      }

      const route = data.routes[0];
      const coords = route?.geometry?.coordinates;
      if (!Array.isArray(coords) || coords.length < 2) continue;

      const latLngs = coords.map(([lng, lat]) => [lat, lng]);
      const result = {
        isStreetSnapped: true,
        latLngs,
        distanceMeters: Number(route.distance) || 0,
        durationSeconds: Number(route.duration) || 0,
      };
      routeCache.set(key, result);
      return result;
    } catch {
      clearTimeout(timer);
      continue;
    }
  }

  return { isStreetSnapped: false, latLngs: [], distanceMeters: 0, durationSeconds: 0 };
}

export function formatRouteDistance(meters) {
  if (!Number.isFinite(meters) || meters <= 0) return '';
  if (meters < 1000) return `${Math.round(meters)} m`;
  return `${(meters / 1000).toFixed(1)} km`;
}

export function formatRouteDuration(seconds) {
  if (!Number.isFinite(seconds) || seconds <= 0) return '';
  const mins = Math.round(seconds / 60);
  if (mins < 1) return '1 dk';
  if (mins < 60) return `${mins} dk`;
  const h = Math.floor(mins / 60);
  const m = mins % 60;
  return m === 0 ? `${h} sa` : `${h} sa ${m} dk`;
}
