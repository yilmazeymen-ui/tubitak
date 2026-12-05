namespace backend.Services;

public readonly record struct GeoBoundingBox(
    double MinLatitude,
    double MaxLatitude,
    double MinLongitude,
    double MaxLongitude,
    bool CrossesAntimeridian
);

public static class GeoMath
{
    private const double EarthRadiusMeters = 6_371_000.0;

    /// <summary>
    /// Verilen merkez nokta ve yarıçap için SQL ön filtrelemesinde kullanılacak
    /// enlem/boylam sınırlayıcı kutusunu (bounding box) hesaplar.
    /// </summary>
    public static GeoBoundingBox CalculateBoundingBox(
        double centerLatitude,
        double centerLongitude,
        double radiusMeters)
    {
        var safeRadius = Math.Max(0.0, radiusMeters);
        var angularRadius = safeRadius / EarthRadiusMeters;
        var latDeltaDeg = RadiansToDegrees(angularRadius);

        var minLat = Math.Max(-90.0, centerLatitude - latDeltaDeg);
        var maxLat = Math.Min(90.0, centerLatitude + latDeltaDeg);

        // Kutuplara çok yakınsa tüm boylam aralığını kapsa.
        if (minLat <= -89.9 || maxLat >= 89.9)
        {
            return new GeoBoundingBox(minLat, maxLat, -180.0, 180.0, false);
        }

        // Kutu sınırlarında en dar cos(lat) değerini kullanarak küresel taşmayı garanti altına al.
        var maxAbsLat = Math.Max(Math.Abs(minLat), Math.Abs(maxLat));
        var cosLat = Math.Max(1e-6, Math.Cos(DegreesToRadians(maxAbsLat)));
        var lngDeltaDeg = RadiansToDegrees(angularRadius / cosLat);

        if (lngDeltaDeg >= 180.0)
        {
            return new GeoBoundingBox(minLat, maxLat, -180.0, 180.0, false);
        }

        var rawMinLng = centerLongitude - lngDeltaDeg;
        var rawMaxLng = centerLongitude + lngDeltaDeg;

        if (rawMinLng < -180.0)
        {
            return new GeoBoundingBox(minLat, maxLat, rawMinLng + 360.0, rawMaxLng, true);
        }

        if (rawMaxLng > 180.0)
        {
            return new GeoBoundingBox(minLat, maxLat, rawMinLng, rawMaxLng - 360.0, true);
        }

        return new GeoBoundingBox(minLat, maxLat, rawMinLng, rawMaxLng, false);
    }

    /// <summary>
    /// İki WGS84 koordinatı arasındaki Haversine mesafesini metre cinsinden hesaplar.
    /// </summary>
    public static double CalculateDistanceMeters(
        double lat1,
        double lon1,
        double lat2,
        double lon2)
    {
        var phi1 = DegreesToRadians(lat1);
        var phi2 = DegreesToRadians(lat2);
        var deltaPhi = DegreesToRadians(lat2 - lat1);
        var deltaLambda = DegreesToRadians(lon2 - lon1);

        var sinHalfDeltaPhi = Math.Sin(deltaPhi / 2.0);
        var sinHalfDeltaLambda = Math.Sin(deltaLambda / 2.0);

        var a = sinHalfDeltaPhi * sinHalfDeltaPhi +
                Math.Cos(phi1) * Math.Cos(phi2) * sinHalfDeltaLambda * sinHalfDeltaLambda;
        var c = 2.0 * Math.Atan2(Math.Sqrt(a), Math.Sqrt(Math.Max(0.0, 1.0 - a)));

        return EarthRadiusMeters * c;
    }

    /// <summary>
    /// Başlangıç noktasından hedef noktaya olan ilk pusula açısını [0, 360) derece aralığında hesaplar.
    /// 0° = Kuzey, 90° = Doğu, 180° = Güney, 270° = Batı.
    /// </summary>
    public static double CalculateBearingDegrees(
        double lat1,
        double lon1,
        double lat2,
        double lon2)
    {
        var phi1 = DegreesToRadians(lat1);
        var phi2 = DegreesToRadians(lat2);
        var deltaLambda = DegreesToRadians(lon2 - lon1);

        var y = Math.Sin(deltaLambda) * Math.Cos(phi2);
        var x = Math.Cos(phi1) * Math.Sin(phi2) -
                Math.Sin(phi1) * Math.Cos(phi2) * Math.Cos(deltaLambda);

        var theta = Math.Atan2(y, x);
        var degrees = RadiansToDegrees(theta);
        return (degrees + 360.0) % 360.0;
    }

    private static double DegreesToRadians(double degrees) => degrees * (Math.PI / 180.0);
    private static double RadiansToDegrees(double radians) => radians * (180.0 / Math.PI);
}
