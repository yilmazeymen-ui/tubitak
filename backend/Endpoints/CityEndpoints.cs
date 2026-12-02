using backend.Data;
using backend.Dtos;
using backend.Models;
using Microsoft.EntityFrameworkCore;

namespace backend.Endpoints;

public static class CityEndpoints
{
    public static IEndpointRouteBuilder MapCityEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/cities").WithTags("Cities");

        group.MapGet("/", async (
            bool? onlyWithPlaces,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            IQueryable<City> query = dbContext.Cities.AsNoTracking();

            if (onlyWithPlaces == true)
            {
                query = query.Where(c => c.Places.Any(p => p.Status == ModerationStatus.Approved));
            }

            var cities = await query
                .OrderBy(c => c.Id)
                .Select(c => new CityDto(
                    c.Id,
                    c.Name,
                    c.Slug,
                    c.Latitude,
                    c.Longitude,
                    c.Places.Count(p => p.Status == ModerationStatus.Approved)
                ))
                .ToListAsync(cancellationToken);

            return Results.Ok(cities);
        })
        .WithName("GetCities");

        group.MapGet("/{idOrSlug}", async (
            string idOrSlug,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            IQueryable<City> query = dbContext.Cities.AsNoTracking();

            if (int.TryParse(idOrSlug, out var cityId))
            {
                query = query.Where(c => c.Id == cityId);
            }
            else
            {
                var slug = idOrSlug.Trim().ToLowerInvariant();
                query = query.Where(c => c.Slug == slug);
            }

            var city = await query
                .Select(c => new CityDto(
                    c.Id,
                    c.Name,
                    c.Slug,
                    c.Latitude,
                    c.Longitude,
                    c.Places.Count(p => p.Status == ModerationStatus.Approved)
                ))
                .FirstOrDefaultAsync(cancellationToken);

            return city is null
                ? Results.NotFound(new { message = $"'{idOrSlug}' ili bulunamadı." })
                : Results.Ok(city);
        })
        .WithName("GetCityByIdOrSlug");

        return app;
    }
}
