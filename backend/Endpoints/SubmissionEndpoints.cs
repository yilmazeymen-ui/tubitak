using System.Security.Claims;
using backend.Data;
using backend.Dtos;
using backend.Models;
using backend.Services;
using Microsoft.EntityFrameworkCore;

namespace backend.Endpoints;

public static class SubmissionEndpoints
{
    public static IEndpointRouteBuilder MapSubmissionEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/submissions")
            .WithTags("Submissions")
            .RequireAuthorization();

        group.MapPost("/", async (
            CreatePlaceSubmissionRequest request,
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            IConfiguration configuration,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            if (!TryGetUserId(principal, out var userId))
            {
                return Results.Unauthorized();
            }

            if (request.ExternalPhotos is { Count: > 0 })
            {
                return Results.BadRequest(new { message = "Harici fotoğraf URL'si yalnızca yöneticiler tarafından eklenebilir." });
            }

            var validationError = SubmissionLimits.ValidateSubmissionFields(
                request.CityId,
                request.Name,
                request.Subtitle,
                request.Category,
                request.Era,
                request.YearLabel,
                request.Latitude,
                request.Longitude,
                request.SymbolType,
                request.Summary,
                request.History,
                request.CulturalNote,
                request.Address,
                request.Sources);

            if (validationError is not null)
            {
                return Results.BadRequest(new { message = validationError });
            }

            var maxOpenPerUser = configuration.GetValue<int?>("Submissions:MaxOpenPerUser")
                ?? SubmissionLimits.DefaultMaxOpenSubmissionsPerUser;

            if (maxOpenPerUser > 0)
            {
                var openCount = await dbContext.HistoricalPlaces
                    .CountAsync(
                        p => p.SubmittedByUserId == userId &&
                             (p.Status == ModerationStatus.Pending || p.Status == ModerationStatus.Rejected),
                        cancellationToken);

                if (openCount >= maxOpenPerUser)
                {
                    return Results.Json(
                        new { message = $"En fazla {maxOpenPerUser} adet bekleyen veya reddedilmiş öneriniz olabilir. Yeni öneri göndermeden önce mevcut önerilerinizin sonuçlanmasını bekleyin." },
                        statusCode: StatusCodes.Status429TooManyRequests);
                }
            }

            var city = await dbContext.Cities
                .AsNoTracking()
                .FirstOrDefaultAsync(c => c.Id == request.CityId, cancellationToken);

            if (city is null)
            {
                return Results.BadRequest(new { message = $"Geçersiz il kodu: {request.CityId}." });
            }

            var submitter = await dbContext.Users
                .AsNoTracking()
                .Where(u => u.Id == userId)
                .Select(u => new { u.DisplayName, u.Email })
                .FirstOrDefaultAsync(cancellationToken);

            SubmissionLimits.TryNormalizeSymbolType(request.SymbolType, out var normalizedSymbolType);

            var placeId = SlugHelper.GeneratePlaceId(request.Name);
            var now = DateTime.UtcNow;

            var place = new HistoricalPlace
            {
                Id = placeId,
                CityId = request.CityId,
                StopNumber = 0,
                Status = ModerationStatus.Pending,
                IsAnonymous = request.IsAnonymous,
                SubmittedByUserId = userId,
                SubmittedByDisplayName = submitter?.DisplayName,
                SubmittedByEmail = submitter?.Email,
                CreatedAtUtc = now,
                Name = request.Name.Trim(),
                Subtitle = request.Subtitle.Trim(),
                Category = request.Category.Trim(),
                Era = request.Era.Trim(),
                YearLabel = request.YearLabel?.Trim() ?? string.Empty,
                Latitude = request.Latitude,
                Longitude = request.Longitude,
                SymbolType = normalizedSymbolType,
                ImageFolder = $"/uploads/places/{placeId}/",
                Summary = request.Summary.Trim(),
                History = request.History?.Trim() ?? string.Empty,
                CulturalNote = request.CulturalNote?.Trim() ?? string.Empty,
                Address = request.Address.Trim()
            };

            if (request.Sources is { Count: > 0 })
            {
                var order = 1;
                foreach (var src in request.Sources.Where(s => !string.IsNullOrWhiteSpace(s)))
                {
                    place.Sources.Add(new PlaceSource
                    {
                        PlaceId = placeId,
                        Name = src.Trim(),
                        SortOrder = order++
                    });
                }
            }

            dbContext.HistoricalPlaces.Add(place);
            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Place,
                Action: "Place.Submitted",
                Summary: $"Yeni mekan önerisi gönderildi: '{place.Name}' ({city.Name}).",
                Level: AuditLogLevel.Info,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new
                {
                    cityId = place.CityId,
                    cityName = city.Name,
                    category = place.Category,
                    isAnonymous = place.IsAnonymous,
                    photoCount = place.Photos.Count
                },
                StatusCode: StatusCodes.Status201Created));

            await dbContext.SaveChangesAsync(cancellationToken);

            place.City = city;
            return Results.Created($"/api/submissions/{place.Id}", MySubmissionDto.FromEntity(place));
        })
        .RequireRateLimiting("submission-write")
        .WithName("CreatePlaceSubmission");

        group.MapGet("/mine", async (
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            if (!TryGetUserId(principal, out var userId))
            {
                return Results.Unauthorized();
            }

            var places = await dbContext.HistoricalPlaces
                .AsNoTracking()
                .Include(p => p.City)
                .Include(p => p.Photos)
                .Include(p => p.Videos)
                .Include(p => p.Sources)
                .Where(p => p.SubmittedByUserId == userId)
                .OrderByDescending(p => p.CreatedAtUtc)
                .ToListAsync(cancellationToken);

            return Results.Ok(places.Select(MySubmissionDto.FromEntity).ToList());
        })
        .WithName("GetMySubmissions");

        group.MapPut("/{id}", async (
            string id,
            UpdatePlaceSubmissionRequest request,
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            if (!TryGetUserId(principal, out var userId))
            {
                return Results.Unauthorized();
            }

            var validationError = SubmissionLimits.ValidateSubmissionFields(
                request.CityId,
                request.Name,
                request.Subtitle,
                request.Category,
                request.Era,
                request.YearLabel,
                request.Latitude,
                request.Longitude,
                request.SymbolType,
                request.Summary,
                request.History,
                request.CulturalNote,
                request.Address,
                request.Sources);

            if (validationError is not null)
            {
                return Results.BadRequest(new { message = validationError });
            }

            var place = await dbContext.HistoricalPlaces
                .Include(p => p.City)
                .Include(p => p.Photos)
                .Include(p => p.Videos)
                .Include(p => p.Sources)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            if (place.SubmittedByUserId != userId)
            {
                return Results.Forbid();
            }

            if (place.Status == ModerationStatus.Approved)
            {
                return Results.BadRequest(new { message = "Onaylanmış kayıtlar kullanıcı tarafından doğrudan düzenlenemez." });
            }

            var city = await dbContext.Cities
                .AsNoTracking()
                .FirstOrDefaultAsync(c => c.Id == request.CityId, cancellationToken);

            if (city is null)
            {
                return Results.BadRequest(new { message = $"Geçersiz il kodu: {request.CityId}." });
            }

            SubmissionLimits.TryNormalizeSymbolType(request.SymbolType, out var normalizedSymbolType);

            place.CityId = request.CityId;
            place.Name = request.Name.Trim();
            place.Subtitle = request.Subtitle.Trim();
            place.Category = request.Category.Trim();
            place.Era = request.Era.Trim();
            place.YearLabel = request.YearLabel?.Trim() ?? string.Empty;
            place.Latitude = request.Latitude;
            place.Longitude = request.Longitude;
            place.SymbolType = string.IsNullOrWhiteSpace(request.SymbolType) ? place.SymbolType : normalizedSymbolType;
            place.Summary = request.Summary.Trim();
            place.History = request.History?.Trim() ?? string.Empty;
            place.CulturalNote = request.CulturalNote?.Trim() ?? string.Empty;
            place.Address = request.Address.Trim();
            place.IsAnonymous = request.IsAnonymous;
            place.UpdatedAtUtc = DateTime.UtcNow;

            var resubmittedFromRejected = place.Status == ModerationStatus.Rejected;
            if (resubmittedFromRejected)
            {
                place.Status = ModerationStatus.Pending;
                place.RejectionReason = null;
                place.ReviewedAtUtc = null;
                place.ReviewedByUserId = null;
            }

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

            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Place,
                Action: "Place.SubmissionUpdated",
                Summary: resubmittedFromRejected
                    ? $"Reddedilen mekan önerisi güncellenip yeniden onaya gönderildi: '{place.Name}'."
                    : $"Mekan önerisi güncellendi: '{place.Name}'.",
                Level: AuditLogLevel.Info,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new
                {
                    cityId = place.CityId,
                    cityName = city.Name,
                    resubmittedFromRejected
                },
                StatusCode: StatusCodes.Status200OK));

            await dbContext.SaveChangesAsync(cancellationToken);
            place.City = city;
            return Results.Ok(MySubmissionDto.FromEntity(place));
        })
        .RequireRateLimiting("submission-write")
        .WithName("UpdateMySubmission");

        group.MapPost("/{id}/photos", async (
            string id,
            HttpRequest httpRequest,
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            LocalPhotoStorageService storageService,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            if (!TryGetUserId(principal, out var userId))
            {
                return Results.Unauthorized();
            }

            if (!httpRequest.HasFormContentType)
            {
                return Results.BadRequest(new { message = "İstek multipart/form-data formatında olmalıdır." });
            }

            var place = await dbContext.HistoricalPlaces
                .Include(p => p.Photos)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            var isAdmin = principal.IsInRole(UserRole.Admin.ToString());
            if (!isAdmin && place.SubmittedByUserId != userId)
            {
                return Results.Forbid();
            }

            if (!isAdmin && place.Status == ModerationStatus.Approved)
            {
                return Results.BadRequest(new { message = "Onaylanmış kayda yalnızca admin fotoğraf ekleyebilir." });
            }

            var form = await httpRequest.ReadFormAsync(cancellationToken);
            if (form.Files.Count == 0)
            {
                return Results.BadRequest(new { message = "En az bir görsel dosyası seçmelisiniz." });
            }

            if (form.Files.Count > SubmissionLimits.MaxFilesPerRequest)
            {
                return Results.BadRequest(new { message = $"Tek seferde en fazla {SubmissionLimits.MaxFilesPerRequest} fotoğraf yüklenebilir." });
            }

            if (place.Photos.Count + form.Files.Count > SubmissionLimits.MaxPhotosPerPlace)
            {
                return Results.BadRequest(new { message = $"Bir mekan için en fazla {SubmissionLimits.MaxPhotosPerPlace} fotoğraf eklenebilir." });
            }

            var captions = form["caption"];
            for (var i = 0; i < form.Files.Count; i++)
            {
                var rawCaption = i < captions.Count
                    ? captions[i]
                    : (captions.Count == 1 ? captions[0] : string.Empty);

                var captionError = SubmissionLimits.ValidateCaption(rawCaption);
                if (captionError is not null)
                {
                    return Results.BadRequest(new { message = captionError });
                }
            }

            var nextSortOrder = place.Photos.Count == 0 ? 1 : place.Photos.Max(p => p.SortOrder) + 1;
            var addedPhotos = new List<PlacePhoto>();

            for (var i = 0; i < form.Files.Count; i++)
            {
                var file = form.Files[i];
                var (relativeUrl, error) = await storageService.SavePlacePhotoAsync(place.Id, file, cancellationToken);
                if (error is not null || relativeUrl is null)
                {
                    foreach (var saved in addedPhotos)
                    {
                        storageService.TryDeleteLocalFile(saved.AssetPath);
                    }

                    return Results.BadRequest(new { message = error ?? "Fotoğraf kaydedilemedi." });
                }

                var caption = i < captions.Count
                    ? captions[i]?.Trim() ?? string.Empty
                    : (captions.Count == 1 ? captions[0]?.Trim() ?? string.Empty : string.Empty);

                var photo = new PlacePhoto
                {
                    PlaceId = place.Id,
                    AssetPath = relativeUrl,
                    Caption = caption,
                    SortOrder = nextSortOrder++
                };

                place.Photos.Add(photo);
                addedPhotos.Add(photo);
            }

            place.UpdatedAtUtc = DateTime.UtcNow;
            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Photo,
                Action: "Photo.Uploaded",
                Summary: $"'{place.Name}' mekanına {addedPhotos.Count} fotoğraf yüklendi.",
                Level: AuditLogLevel.Info,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new
                {
                    count = addedPhotos.Count,
                    assetPaths = addedPhotos.Select(p => p.AssetPath).ToList(),
                    uploadedByAdmin = isAdmin
                },
                StatusCode: StatusCodes.Status201Created));

            try
            {
                await dbContext.SaveChangesAsync(cancellationToken);
            }
            catch
            {
                foreach (var saved in addedPhotos)
                {
                    storageService.TryDeleteLocalFile(saved.AssetPath);
                }

                throw;
            }

            var result = addedPhotos
                .Select(p => new SubmissionPhotoDto(p.Id, p.AssetPath, p.Caption, p.SortOrder))
                .ToList();

            return Results.Created($"/api/submissions/{place.Id}/photos", result);
        })
        .RequireRateLimiting("photo-upload")
        .DisableAntiforgery()
        .WithName("UploadSubmissionPhotos");

        group.MapDelete("/{id}/photos/{photoId:int}", async (
            string id,
            int photoId,
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            LocalPhotoStorageService storageService,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            if (!TryGetUserId(principal, out var userId))
            {
                return Results.Unauthorized();
            }

            var place = await dbContext.HistoricalPlaces
                .Include(p => p.Photos)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            var isAdmin = principal.IsInRole(UserRole.Admin.ToString());
            if (!isAdmin && place.SubmittedByUserId != userId)
            {
                return Results.Forbid();
            }

            if (!isAdmin && place.Status == ModerationStatus.Approved)
            {
                return Results.BadRequest(new { message = "Onaylanmış kayıttan yalnızca admin fotoğraf silebilir." });
            }

            var photo = place.Photos.FirstOrDefault(p => p.Id == photoId);
            if (photo is null)
            {
                return Results.NotFound(new { message = "Fotoğraf bulunamadı." });
            }

            dbContext.PlacePhotos.Remove(photo);
            place.UpdatedAtUtc = DateTime.UtcNow;
            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Photo,
                Action: "Photo.Deleted",
                Summary: $"'{place.Name}' mekanından fotoğraf (#{photo.Id}) silindi.",
                Level: AuditLogLevel.Warning,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new
                {
                    photoId = photo.Id,
                    assetPath = photo.AssetPath,
                    deletedByAdmin = isAdmin
                },
                StatusCode: StatusCodes.Status204NoContent));

            await dbContext.SaveChangesAsync(cancellationToken);

            storageService.TryDeleteLocalFile(photo.AssetPath);
            return Results.NoContent();
        })
        .WithName("DeleteSubmissionPhoto");

        return app;
    }

    private static bool TryGetUserId(ClaimsPrincipal principal, out Guid userId)
    {
        var raw = principal.FindFirstValue(ClaimTypes.NameIdentifier);
        return Guid.TryParse(raw, out userId);
    }
}
