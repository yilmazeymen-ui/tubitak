using backend.Data;
using backend.Models;
using backend.Services;
using Microsoft.EntityFrameworkCore;

namespace backend.Tests;

public class GeoMathTests
{
    [Fact]
    public void CalculateDistanceMeters_SamePoint_ReturnsZero()
    {
        var distance = GeoMath.CalculateDistanceMeters(40.149612, 26.402049, 40.149612, 26.402049);
        Assert.Equal(0.0, distance, precision: 6);
    }

    [Fact]
    public void CalculateDistanceAndBearing_NorthwardPoint_IsAccurate()
    {
        // Çanakkale Saat Kulesi -> ~111.2 m kuzey (~0.001 derece)
        const double lat1 = 40.149612;
        const double lng1 = 26.402049;
        const double lat2 = 40.150612;
        const double lng2 = 26.402049;

        var distance = GeoMath.CalculateDistanceMeters(lat1, lng1, lat2, lng2);
        var bearing = GeoMath.CalculateBearingDegrees(lat1, lng1, lat2, lng2);

        Assert.InRange(distance, 110.0, 112.5);
        Assert.True(bearing < 0.5 || bearing > 359.5, $"Expected northward bearing near 0°, got {bearing}");
    }

    [Fact]
    public void CalculateBearingDegrees_EastSouthWest_ReturnExpectedAngles()
    {
        const double lat = 40.15;
        const double lng = 26.40;

        var east = GeoMath.CalculateBearingDegrees(lat, lng, lat, lng + 0.01);
        var south = GeoMath.CalculateBearingDegrees(lat, lng, lat - 0.01, lng);
        var west = GeoMath.CalculateBearingDegrees(lat, lng, lat, lng - 0.01);

        Assert.InRange(east, 89.0, 91.0);
        Assert.InRange(south, 179.0, 181.0);
        Assert.InRange(west, 269.0, 271.0);
    }

    [Fact]
    public void CalculateBoundingBox_ContainsPointsInsideRadius_AndExcludesFarPoints()
    {
        const double centerLat = 40.149612;
        const double centerLng = 26.402049;
        const double radiusMeters = 500.0;

        var box = GeoMath.CalculateBoundingBox(centerLat, centerLng, radiusMeters);

        Assert.False(box.CrossesAntimeridian);
        Assert.True(box.MinLatitude < centerLat && box.MaxLatitude > centerLat);
        Assert.True(box.MinLongitude < centerLng && box.MaxLongitude > centerLng);

        // 300 m kuzeydoğudaki nokta kutunun içinde olmalı
        const double nearLat = 40.1515;
        const double nearLng = 26.4045;
        Assert.True(GeoMath.CalculateDistanceMeters(centerLat, centerLng, nearLat, nearLng) <= radiusMeters);
        Assert.InRange(nearLat, box.MinLatitude, box.MaxLatitude);
        Assert.InRange(nearLng, box.MinLongitude, box.MaxLongitude);

        // Gelibolu (~25 km uzak) kutunun dışında kalmalı
        const double farLat = 40.4125;
        const double farLng = 26.6708;
        Assert.False(
            farLat >= box.MinLatitude && farLat <= box.MaxLatitude &&
            farLng >= box.MinLongitude && farLng <= box.MaxLongitude);
    }

    [Fact]
    public void CalculateBoundingBox_NearAntimeridian_SetsWraparoundFlag()
    {
        var box = GeoMath.CalculateBoundingBox(0.0, 179.95, 20_000.0);

        Assert.True(box.CrossesAntimeridian);
        Assert.True(box.MinLongitude > 179.0);
        Assert.True(box.MaxLongitude < -179.0);
    }

    [Fact]
    public async Task NearbyArBoundingBoxQuery_FiltersOutFarPendingAndDisabledPlaces()
    {
        var options = new DbContextOptionsBuilder<AppDbContext>()
            .UseInMemoryDatabase($"NearbyArTest_{Guid.NewGuid():N}")
            .Options;

        await using var db = new AppDbContext(options);

        var city = new City
        {
            Id = 17,
            Name = "Çanakkale",
            Slug = "canakkale",
            Latitude = 40.1494,
            Longitude = 26.4036
        };
        db.Cities.Add(city);

        db.HistoricalPlaces.AddRange(
            new HistoricalPlace
            {
                Id = "saat_kulesi",
                CityId = 17,
                Name = "Saat Kulesi",
                Latitude = 40.149612,
                Longitude = 26.402049,
                Status = ModerationStatus.Approved,
                ArEnabled = true,
                ArTriggerRadiusMeters = 150
            },
            new HistoricalPlace
            {
                Id = "disabled_ar",
                CityId = 17,
                Name = "AR Kapalı Durak",
                Latitude = 40.149700,
                Longitude = 26.402100,
                Status = ModerationStatus.Approved,
                ArEnabled = false
            },
            new HistoricalPlace
            {
                Id = "pending_place",
                CityId = 17,
                Name = "Bekleyen Durak",
                Latitude = 40.149750,
                Longitude = 26.402150,
                Status = ModerationStatus.Pending,
                ArEnabled = true
            },
            new HistoricalPlace
            {
                Id = "istanbul_far",
                CityId = 17,
                Name = "Uzak Durak",
                Latitude = 41.0082,
                Longitude = 28.9784,
                Status = ModerationStatus.Approved,
                ArEnabled = true
            });

        await db.SaveChangesAsync();

        var box = GeoMath.CalculateBoundingBox(40.1495, 26.4020, 500.0);
        var matched = await db.HistoricalPlaces
            .AsNoTracking()
            .Where(p =>
                p.Status == ModerationStatus.Approved &&
                p.ArEnabled &&
                p.Latitude >= box.MinLatitude &&
                p.Latitude <= box.MaxLatitude &&
                p.Longitude >= box.MinLongitude &&
                p.Longitude <= box.MaxLongitude)
            .Select(p => p.Id)
            .ToListAsync();

        Assert.Single(matched);
        Assert.Equal("saat_kulesi", matched[0]);
    }
}
