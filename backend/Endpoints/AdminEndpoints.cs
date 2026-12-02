using System.Security.Claims;
using backend.Data;
using backend.Dtos;
using backend.Models;
using backend.Services;
using Microsoft.EntityFrameworkCore;

namespace backend.Endpoints;

public static class AdminEndpoints
{
    public static IEndpointRouteBuilder MapAdminEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/admin")
            .WithTags("Admin")
            .RequireAuthorization(policy => policy.RequireRole(UserRole.Admin.ToString()));

        group.MapGet("/submissions", async (
            string? status,
            int? cityId,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var query = dbContext.HistoricalPlaces
                .AsNoTracking()
                .Include(p => p.City)
                .Include(p => p.SubmittedByUser)
                .Include(p => p.ReviewedByUser)
                .Include(p => p.Photos)
                .Include(p => p.Sources)
                .AsQueryable();

            if (!string.IsNullOrWhiteSpace(status))
            {
                if (!Enum.TryParse<ModerationStatus>(status.Trim(), ignoreCase: true, out var parsedStatus))
                {
                    return Results.BadRequest(new { message = "Geçersiz durum filtresi. Pending, Approved veya Rejected kullanın." });
                }

                query = query.Where(p => p.Status == parsedStatus);
            }

            if (cityId.HasValue)
            {
                query = query.Where(p => p.CityId == cityId.Value);
            }

            var places = await query
                .OrderByDescending(p => p.CreatedAtUtc)
                .ToListAsync(cancellationToken);

            return Results.Ok(places.Select(AdminSubmissionDto.FromEntity).ToList());
        })
        .WithName("AdminGetSubmissions");

        group.MapGet("/submissions/{id}", async (
            string id,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var place = await dbContext.HistoricalPlaces
                .AsNoTracking()
                .Include(p => p.City)
                .Include(p => p.SubmittedByUser)
                .Include(p => p.ReviewedByUser)
                .Include(p => p.Photos)
                .Include(p => p.Sources)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            return place is null
                ? Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." })
                : Results.Ok(AdminSubmissionDto.FromEntity(place));
        })
        .WithName("AdminGetSubmissionById");

        group.MapPut("/submissions/{id}", async (
            string id,
            UpdatePlaceSubmissionRequest request,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var validationError = SubmissionEndpoints.ValidateSubmissionFields(
                request.CityId,
                request.Name,
                request.Subtitle,
                request.Category,
                request.Era,
                request.Latitude,
                request.Longitude,
                request.Summary,
                request.Address);

            if (validationError is not null)
            {
                return Results.BadRequest(new { message = validationError });
            }

            var place = await dbContext.HistoricalPlaces
                .Include(p => p.City)
                .Include(p => p.SubmittedByUser)
                .Include(p => p.ReviewedByUser)
                .Include(p => p.Photos)
                .Include(p => p.Sources)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            var city = await dbContext.Cities
                .AsNoTracking()
                .FirstOrDefaultAsync(c => c.Id == request.CityId, cancellationToken);

            if (city is null)
            {
                return Results.BadRequest(new { message = $"Geçersiz il kodu: {request.CityId}." });
            }

            place.CityId = request.CityId;
            place.Name = request.Name.Trim();
            place.Subtitle = request.Subtitle.Trim();
            place.Category = request.Category.Trim();
            place.Era = request.Era.Trim();
            place.YearLabel = request.YearLabel?.Trim() ?? string.Empty;
            place.Latitude = request.Latitude;
            place.Longitude = request.Longitude;
            place.SymbolType = string.IsNullOrWhiteSpace(request.SymbolType) ? place.SymbolType : request.SymbolType.Trim();
            place.Summary = request.Summary.Trim();
            place.History = request.History?.Trim() ?? string.Empty;
            place.CulturalNote = request.CulturalNote?.Trim() ?? string.Empty;
            place.Address = request.Address.Trim();
            place.IsAnonymous = request.IsAnonymous;
            place.UpdatedAtUtc = DateTime.UtcNow;

            if (request.Sources is not null)
            {
                dbContext.PlaceSources.RemoveRange(place.Sources);
                place.Sources.Clear();
                var order = 1;
                foreach (var src in request.Sources.Where(s => !string.IsNullOrWhiteSpace(s)))
                {
                    place.Sources.Add(new PlaceSource
                    {
                        PlaceId = place.Id,
                        Name = src.Trim(),
                        SortOrder = order++
                    });
                }
            }

            await dbContext.SaveChangesAsync(cancellationToken);
            place.City = city;
            return Results.Ok(AdminSubmissionDto.FromEntity(place));
        })
        .WithName("AdminUpdateSubmission");

        group.MapPost("/submissions/{id}/approve", async (
            string id,
            ApproveSubmissionRequest? request,
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var adminIdRaw = principal.FindFirstValue(ClaimTypes.NameIdentifier);
            if (!Guid.TryParse(adminIdRaw, out var adminId))
            {
                return Results.Unauthorized();
            }

            var place = await dbContext.HistoricalPlaces
                .Include(p => p.City)
                .Include(p => p.SubmittedByUser)
                .Include(p => p.ReviewedByUser)
                .Include(p => p.Photos)
                .Include(p => p.Sources)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            if (request?.StopNumber is > 0)
            {
                place.StopNumber = request.StopNumber.Value;
            }
            else if (place.StopNumber <= 0)
            {
                var maxStopNumber = await dbContext.HistoricalPlaces
                    .Where(p => p.CityId == place.CityId && p.Status == ModerationStatus.Approved)
                    .Select(p => (int?)p.StopNumber)
                    .MaxAsync(cancellationToken) ?? 0;

                place.StopNumber = maxStopNumber + 1;
            }

            place.Status = ModerationStatus.Approved;
            place.RejectionReason = null;
            place.ReviewedByUserId = adminId;
            place.ReviewedAtUtc = DateTime.UtcNow;
            place.UpdatedAtUtc = DateTime.UtcNow;

            await dbContext.SaveChangesAsync(cancellationToken);

            place.ReviewedByUser = await dbContext.Users
                .AsNoTracking()
                .FirstOrDefaultAsync(u => u.Id == adminId, cancellationToken);

            return Results.Ok(AdminSubmissionDto.FromEntity(place));
        })
        .WithName("AdminApproveSubmission");

        group.MapPost("/submissions/{id}/reject", async (
            string id,
            RejectSubmissionRequest request,
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var adminIdRaw = principal.FindFirstValue(ClaimTypes.NameIdentifier);
            if (!Guid.TryParse(adminIdRaw, out var adminId))
            {
                return Results.Unauthorized();
            }

            if (string.IsNullOrWhiteSpace(request.Reason))
            {
                return Results.BadRequest(new { message = "Red gerekçesi zorunludur." });
            }

            var place = await dbContext.HistoricalPlaces
                .Include(p => p.City)
                .Include(p => p.SubmittedByUser)
                .Include(p => p.ReviewedByUser)
                .Include(p => p.Photos)
                .Include(p => p.Sources)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            place.Status = ModerationStatus.Rejected;
            place.RejectionReason = request.Reason.Trim();
            place.ReviewedByUserId = adminId;
            place.ReviewedAtUtc = DateTime.UtcNow;
            place.UpdatedAtUtc = DateTime.UtcNow;

            await dbContext.SaveChangesAsync(cancellationToken);

            place.ReviewedByUser = await dbContext.Users
                .AsNoTracking()
                .FirstOrDefaultAsync(u => u.Id == adminId, cancellationToken);

            return Results.Ok(AdminSubmissionDto.FromEntity(place));
        })
        .WithName("AdminRejectSubmission");

        group.MapDelete("/places/{id}", async (
            string id,
            AppDbContext dbContext,
            LocalPhotoStorageService storageService,
            CancellationToken cancellationToken) =>
        {
            var place = await dbContext.HistoricalPlaces
                .Include(p => p.Photos)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            var photoPaths = place.Photos.Select(p => p.AssetPath).ToList();

            dbContext.HistoricalPlaces.Remove(place);
            await dbContext.SaveChangesAsync(cancellationToken);

            foreach (var path in photoPaths)
            {
                storageService.TryDeleteLocalFile(path);
            }

            return Results.NoContent();
        })
        .WithName("AdminDeletePlace");

        group.MapPost("/users/{userId:guid}/role", async (
            Guid userId,
            UpdateUserRoleRequest request,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            if (!Enum.TryParse<UserRole>(request.Role?.Trim(), ignoreCase: true, out var newRole))
            {
                return Results.BadRequest(new { message = "Geçersiz rol. 'User' veya 'Admin' olmalıdır." });
            }

            var user = await dbContext.Users
                .FirstOrDefaultAsync(u => u.Id == userId, cancellationToken);

            if (user is null)
            {
                return Results.NotFound(new { message = "Kullanıcı bulunamadı." });
            }

            user.Role = newRole;
            await dbContext.SaveChangesAsync(cancellationToken);

            return Results.Ok(UserProfileDto.FromEntity(user));
        })
        .WithName("AdminUpdateUserRole");

        return app;
    }
}
