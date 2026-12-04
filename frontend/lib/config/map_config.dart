import 'package:latlong2/latlong.dart';

/// Çanakkale merkez harita başlangıç konumu.
const LatLng canakkaleCenter = LatLng(40.1494, 26.4036);

/// Haritanın Çanakkale ve çevresiyle sınırlanması için coğrafi sınırlar.
const LatLng canakkaleSouthWestBound = LatLng(39.70, 25.85);
const LatLng canakkaleNorthEastBound = LatLng(40.55, 27.10);

/// Uydu (Esri), gündüz sokak (OSM) ve karanlık sokak (CartoDB Dark Matter) harita karo URL'leri.
const String satelliteMapTileUrl =
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
const String lightStreetMapTileUrl =
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const String darkStreetMapTileUrl =
    'https://a.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png';

String resolveMapTileUrl({
  required bool isSatellite,
  required bool isDarkMode,
}) {
  if (isSatellite) return satelliteMapTileUrl;
  return isDarkMode ? darkStreetMapTileUrl : lightStreetMapTileUrl;
}
