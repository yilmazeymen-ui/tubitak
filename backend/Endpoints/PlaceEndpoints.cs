using backend.Data;
using backend.Dtos;
using backend.Models;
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
                .Include(p => p.City)
                .Include(p => p.SubmittedByUser)
                .Include(p => p.Photos)
                .Include(p => p.Sources)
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

        group.MapGet("/{id}", async (
            string id,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var place = await dbContext.HistoricalPlaces
                .AsNoTracking()
                .Include(p => p.City)
                .Include(p => p.SubmittedByUser)
                .Include(p => p.Photos)
                .Include(p => p.Sources)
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
