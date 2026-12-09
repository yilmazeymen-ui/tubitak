using backend.Data;
using backend.Dtos;
using backend.Models;
using backend.Services;
using Microsoft.EntityFrameworkCore;

namespace backend.Endpoints;

public static class PlaceEndpoints
{
    public static IEndpointRouteBuilder MapPlaceEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/places").WithTags("Places");

        group.MapGet("/", async (
            int? cityId,
            string? citySlug,
            string? category,
            string? era,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var query = dbContext.HistoricalPlaces
                .AsNoTracking()
                .AsSplitQuery()
                .Include(p => p.City)
                .Include(p => p.SubmittedByUser)
                .Include(p => p.Photos)
                .Include(p => p.Videos)
                .Include(p => p.Sources)
                .Include(p => p.ArAudioTrack)
                .Include(p => p.ArFocusCues)
                    .ThenInclude(c => c.TargetPlace)
                .Where(p => p.Status == ModerationStatus.Approved);

            if (cityId.HasValue)
            {
                query = query.Where(p => p.CityId == cityId.Value);
            }

            if (!string.IsNullOrWhiteSpace(citySlug))
            {
                var normalizedSlug = citySlug.Trim().ToLowerInvariant();
                query = query.Where(p => p.City.Slug == normalizedSlug);
            }

            if (!string.IsNullOrWhiteSpace(category))
            {
                var normalizedCategory = category.Trim();
                query = query.Where(p => p.Category == normalizedCategory);
            }

            if (!string.IsNullOrWhiteSpace(era))
            {
                var normalizedEra = era.Trim();
                query = query.Where(p => p.Era == normalizedEra);
            }

            var places = await query
                .OrderBy(p => p.CityId)
                .ThenBy(p => p.StopNumber)
                .ThenBy(p => p.Name)
                .ToListAsync(cancellationToken);

            var dtos = places.Select(HistoricalPlaceDto.FromEntity).ToList();
            return Results.Ok(dtos);
        })
        .WithName("GetHistoricalPlaces");

        group.MapGet("/nearby-ar", async (
            double lat,
            double lng,
            double? radiusMeters,
            int? limit,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            if (double.IsNaN(lat) || double.IsInfinity(lat) || lat < -90.0 || lat > 90.0 ||
                double.IsNaN(lng) || double.IsInfinity(lng) || lng < -180.0 || lng > 180.0)
            {
                return Results.BadRequest(new { message = "Geçerli enlem (-90..90) ve boylam (-180..180) değerleri gönderilmelidir." });
            }

            var effectiveRadius = Math.Clamp(radiusMeters ?? 500.0, 10.0, 50_000.0);
            var effectiveLimit = Math.Clamp(limit ?? 10, 1, 50);
            var boundingBox = GeoMath.CalculateBoundingBox(lat, lng, effectiveRadius);

            var query = dbContext.HistoricalPlaces
                .AsNoTracking()
                .AsSplitQuery()
                .Include(p => p.City)
                .Include(p => p.SubmittedByUser)
                .Include(p => p.Photos)
                .Include(p => p.Videos)
                .Include(p => p.Sources)
                .Include(p => p.ArAudioTrack)
                .Include(p => p.ArFocusCues)
                    .ThenInclude(c => c.TargetPlace)
                .Where(p =>
                    p.Status == ModerationStatus.Approved &&
                    p.ArEnabled &&
                    p.Latitude >= boundingBox.MinLatitude &&
                    p.Latitude <= boundingBox.MaxLatitude);

            query = boundingBox.CrossesAntimeridian
                ? query.Where(p => p.Longitude >= boundingBox.MinLongitude || p.Longitude <= boundingBox.MaxLongitude)
                : query.Where(p => p.Longitude >= boundingBox.MinLongitude && p.Longitude <= boundingBox.MaxLongitude);

            var places = await query.ToListAsync(cancellationToken);

            var nearby = places
                .Select(place =>
                {
                    var distance = GeoMath.CalculateDistanceMeters(lat, lng, place.Latitude, place.Longitude);
                    var bearing = GeoMath.CalculateBearingDegrees(lat, lng, place.Latitude, place.Longitude);
                    var triggerRadius = place.ArTriggerRadiusMeters > 0 ? place.ArTriggerRadiusMeters : 150;

                    return new NearbyArPlaceDto(
                        Place: HistoricalPlaceDto.FromEntity(place),
                        DistanceMeters: Math.Round(distance, 1),
                        BearingDegrees: Math.Round(bearing, 1),
                        IsWithinTriggerRadius: distance <= triggerRadius
                    );
                })
                .Where(item => item.DistanceMeters <= effectiveRadius)
                .OrderBy(item => item.DistanceMeters)
                .Take(effectiveLimit)
                .ToList();

            return Results.Ok(nearby);
        })
        .WithName("GetNearbyArPlaces");

        group.MapGet("/{id}", async (
            string id,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var place = await dbContext.HistoricalPlaces
                .AsNoTracking()
                .AsSplitQuery()
                .Include(p => p.City)
                .Include(p => p.SubmittedByUser)
                .Include(p => p.Photos)
                .Include(p => p.Videos)
                .Include(p => p.Sources)
                .Include(p => p.ArAudioTrack)
                .Include(p => p.ArFocusCues)
                    .ThenInclude(c => c.TargetPlace)
                .FirstOrDefaultAsync(
                    p => p.Id == id && p.Status == ModerationStatus.Approved,
                    cancellationToken);

            return place is null
                ? Results.NotFound(new { message = $"Historical place '{id}' was not found." })
                : Results.Ok(HistoricalPlaceDto.FromEntity(place));
        })
        .WithName("GetHistoricalPlaceById");

        return app;
    }
}
