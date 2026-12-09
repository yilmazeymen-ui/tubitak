using System.Globalization;
using System.Security.Claims;
using backend.Data;
using backend.Dtos;
using backend.Models;
using backend.Services;
using Microsoft.AspNetCore.Mvc;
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
                .AsSplitQuery()
                .Include(p => p.City)
                .Include(p => p.SubmittedByUser)
                .Include(p => p.ReviewedByUser)
                .Include(p => p.Photos)
                .Include(p => p.Videos)
                .Include(p => p.Sources)
                .Include(p => p.ArFocusCues)
                .AsQueryable();

            if (!string.IsNullOrWhiteSpace(status))
            {
                if (!TryParseEnumName<ModerationStatus>(status, out var parsedStatus))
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
                .Include(p => p.Videos)
                .Include(p => p.Sources)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            return place is null
                ? Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." })
                : Results.Ok(AdminSubmissionDto.FromEntity(place));
        })
        .WithName("AdminGetSubmissionById");

        group.MapPost("/places", async (
            AdminCreatePlaceRequest request,
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var adminIdRaw = principal.FindFirstValue(ClaimTypes.NameIdentifier);
            if (!Guid.TryParse(adminIdRaw, out var adminId))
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

            var externalPhotoError = SubmissionLimits.ValidateExternalPhotos(
                request.ExternalPhotos,
                existingPhotoCount: 0,
                out var validatedExternalPhotos);

            if (externalPhotoError is not null)
            {
                return Results.BadRequest(new { message = externalPhotoError });
            }

            var status = ModerationStatus.Approved;
            if (!string.IsNullOrWhiteSpace(request.Status))
            {
                if (!TryParseEnumName<ModerationStatus>(request.Status, out status))
                {
                    return Results.BadRequest(new { message = "Geçersiz durum. Pending, Approved veya Rejected kullanın." });
                }
            }

            var city = await dbContext.Cities
                .AsNoTracking()
                .FirstOrDefaultAsync(c => c.Id == request.CityId, cancellationToken);

            if (city is null)
            {
                return Results.BadRequest(new { message = $"Geçersiz il kodu: {request.CityId}." });
            }

            var stopNumber = request.StopNumber ?? 0;
            if (stopNumber <= 0 && status == ModerationStatus.Approved)
            {
                var maxStopNumber = await dbContext.HistoricalPlaces
                    .Where(p => p.CityId == request.CityId && p.Status == ModerationStatus.Approved)
                    .Select(p => (int?)p.StopNumber)
                    .MaxAsync(cancellationToken) ?? 0;

                stopNumber = maxStopNumber + 1;
            }

            var adminUser = await dbContext.Users
                .AsNoTracking()
                .FirstOrDefaultAsync(u => u.Id == adminId, cancellationToken);

            SubmissionLimits.TryNormalizeSymbolType(request.SymbolType, out var normalizedSymbolType);

            var placeId = SlugHelper.GeneratePlaceId(request.Name);
            var now = DateTime.UtcNow;

            var place = new HistoricalPlace
            {
                Id = placeId,
                CityId = request.CityId,
                StopNumber = stopNumber,
                Status = status,
                IsAnonymous = request.IsAnonymous,
                SubmittedByUserId = adminId,
                SubmittedByDisplayName = adminUser?.DisplayName,
                SubmittedByEmail = adminUser?.Email,
                ReviewedByUserId = status == ModerationStatus.Pending ? null : adminId,
                ReviewedByDisplayName = status == ModerationStatus.Pending ? null : adminUser?.DisplayName,
                ReviewedAtUtc = status == ModerationStatus.Pending ? null : now,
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
                Address = request.Address.Trim(),
                ArHeightMeters = request.ArHeightMeters.HasValue &&
                                 !double.IsNaN(request.ArHeightMeters.Value) &&
                                 !double.IsInfinity(request.ArHeightMeters.Value)
                    ? Math.Clamp(request.ArHeightMeters.Value, 0.0, 500.0)
                    : 2.0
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

            if (validatedExternalPhotos.Count > 0)
            {
                var order = 1;
                foreach (var (url, caption) in validatedExternalPhotos)
                {
                    place.Photos.Add(new PlacePhoto
                    {
                        PlaceId = placeId,
                        AssetPath = url,
                        Caption = caption,
                        SortOrder = order++
                    });
                }
            }

            dbContext.HistoricalPlaces.Add(place);
            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Place,
                Action: "Place.CreatedByAdmin",
                Summary: $"Admin tarafından mekan oluşturuldu: '{place.Name}' ({city.Name}, {place.Status}).",
                Level: AuditLogLevel.Info,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new
                {
                    cityId = place.CityId,
                    cityName = city.Name,
                    status = place.Status.ToString(),
                    stopNumber = place.StopNumber,
                    photoCount = place.Photos.Count
                },
                StatusCode: StatusCodes.Status201Created));

            await dbContext.SaveChangesAsync(cancellationToken);

            place.City = city;
            place.SubmittedByUser = adminUser;
            place.ReviewedByUser = status == ModerationStatus.Pending ? null : adminUser;

            return Results.Created($"/api/admin/submissions/{place.Id}", AdminSubmissionDto.FromEntity(place));
        })
        .WithName("AdminCreatePlace");

        group.MapPut("/submissions/{id}", async (
            string id,
            AdminUpdatePlaceRequest request,
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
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
                .Include(p => p.SubmittedByUser)
                .Include(p => p.ReviewedByUser)
                .Include(p => p.Photos)
                .Include(p => p.Videos)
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

            var oldStatus = place.Status;
            var oldCityId = place.CityId;
            var oldName = place.Name;

            if (!string.IsNullOrWhiteSpace(request.Status))
            {
                if (!TryParseEnumName<ModerationStatus>(request.Status, out var parsedStatus))
                {
                    return Results.BadRequest(new { message = "Geçersiz durum. Pending, Approved veya Rejected kullanın." });
                }

                place.Status = parsedStatus;
                if (parsedStatus == ModerationStatus.Approved)
                {
                    place.RejectionReason = null;
                    if (Guid.TryParse(principal.FindFirstValue(ClaimTypes.NameIdentifier), out var adminId))
                    {
                        place.ReviewedByUserId = adminId;
                        place.ReviewedByDisplayName = principal.FindFirstValue(ClaimTypes.Name);
                        place.ReviewedAtUtc = DateTime.UtcNow;
                    }
                }
            }

            if (request.StopNumber.HasValue && request.StopNumber.Value >= 0)
            {
                place.StopNumber = request.StopNumber.Value;
            }

            if (request.ArHeightMeters.HasValue &&
                !double.IsNaN(request.ArHeightMeters.Value) &&
                !double.IsInfinity(request.ArHeightMeters.Value))
            {
                place.ArHeightMeters = Math.Clamp(request.ArHeightMeters.Value, 0.0, 500.0);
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
                Action: "Place.UpdatedByAdmin",
                Summary: $"Mekan kaydı güncellendi: '{place.Name}'.",
                Level: AuditLogLevel.Info,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new
                {
                    oldName,
                    newName = place.Name,
                    oldCityId,
                    newCityId = place.CityId,
                    oldStatus = oldStatus.ToString(),
                    newStatus = place.Status.ToString(),
                    stopNumber = place.StopNumber
                },
                StatusCode: StatusCodes.Status200OK));

            await dbContext.SaveChangesAsync(cancellationToken);
            place.City = city;
            if (place.ReviewedByUserId.HasValue && place.ReviewedByUser?.Id != place.ReviewedByUserId)
            {
                place.ReviewedByUser = await dbContext.Users
                    .AsNoTracking()
                    .FirstOrDefaultAsync(u => u.Id == place.ReviewedByUserId.Value, cancellationToken);
            }

            return Results.Ok(AdminSubmissionDto.FromEntity(place));
        })
        .WithName("AdminUpdateSubmission");

        group.MapPost("/places/{id}/photos/external", async (
            string id,
            AdminAddExternalPhotoRequest request,
            AppDbContext dbContext,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var urlError = SubmissionLimits.ValidateExternalPhotoUrl(request.Url, out var normalizedUrl);
            if (urlError is not null)
            {
                return Results.BadRequest(new { message = urlError });
            }

            var captionError = SubmissionLimits.ValidateCaption(request.Caption);
            if (captionError is not null)
            {
                return Results.BadRequest(new { message = captionError });
            }

            var place = await dbContext.HistoricalPlaces
                .Include(p => p.Photos)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            if (place.Photos.Count >= SubmissionLimits.MaxPhotosPerPlace)
            {
                return Results.BadRequest(new { message = $"Bir mekan için en fazla {SubmissionLimits.MaxPhotosPerPlace} fotoğraf eklenebilir." });
            }

            var nextSortOrder = place.Photos.Count == 0 ? 1 : place.Photos.Max(p => p.SortOrder) + 1;
            var photo = new PlacePhoto
            {
                PlaceId = place.Id,
                AssetPath = normalizedUrl,
                Caption = request.Caption?.Trim() ?? string.Empty,
                SortOrder = nextSortOrder
            };

            place.Photos.Add(photo);
            place.UpdatedAtUtc = DateTime.UtcNow;
            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Photo,
                Action: "Photo.ExternalAdded",
                Summary: $"'{place.Name}' mekanına harici fotoğraf eklendi.",
                Level: AuditLogLevel.Info,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new { url = photo.AssetPath, caption = photo.Caption, sortOrder = photo.SortOrder },
                StatusCode: StatusCodes.Status201Created));

            await dbContext.SaveChangesAsync(cancellationToken);

            return Results.Created(
                $"/api/admin/places/{place.Id}/photos/{photo.Id}",
                new SubmissionPhotoDto(photo.Id, photo.AssetPath, photo.Caption, photo.SortOrder));
        })
        .WithName("AdminAddExternalPhoto");

        group.MapPut("/places/{id}/photos/{photoId:int}", async (
            string id,
            int photoId,
            AdminUpdatePhotoRequest request,
            AppDbContext dbContext,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var place = await dbContext.HistoricalPlaces
                .Include(p => p.Photos)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            var photo = place.Photos.FirstOrDefault(p => p.Id == photoId);
            if (photo is null)
            {
                return Results.NotFound(new { message = "Fotoğraf bulunamadı." });
            }

            if (request.Caption is not null)
            {
                var captionError = SubmissionLimits.ValidateCaption(request.Caption);
                if (captionError is not null)
                {
                    return Results.BadRequest(new { message = captionError });
                }

                photo.Caption = request.Caption.Trim();
            }

            if (request.SortOrder.HasValue && request.SortOrder.Value > 0)
            {
                photo.SortOrder = request.SortOrder.Value;
            }

            place.UpdatedAtUtc = DateTime.UtcNow;
            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Photo,
                Action: "Photo.Updated",
                Summary: $"'{place.Name}' mekanının fotoğrafı (#{photo.Id}) güncellendi.",
                Level: AuditLogLevel.Info,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new { photoId = photo.Id, caption = photo.Caption, sortOrder = photo.SortOrder },
                StatusCode: StatusCodes.Status200OK));

            await dbContext.SaveChangesAsync(cancellationToken);

            return Results.Ok(new SubmissionPhotoDto(photo.Id, photo.AssetPath, photo.Caption, photo.SortOrder));
        })
        .WithName("AdminUpdatePhoto");

        var configuration = app.ServiceProvider.GetRequiredService<IConfiguration>();
        var maxVideoFileBytes = configuration.GetValue<long?>("Upload:MaxVideoFileSizeBytes")
            ?? LocalVideoStorageService.DefaultMaxVideoFileSizeBytes;
        var maxVideoRequestBytes = (maxVideoFileBytes * SubmissionLimits.MaxVideosPerPlace) + (5L * 1024 * 1024);

        group.MapGet("/places/{id}/videos", async (
            string id,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var placeExists = await dbContext.HistoricalPlaces
                .AsNoTracking()
                .AnyAsync(p => p.Id == id, cancellationToken);

            if (!placeExists)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            var videos = await dbContext.PlaceVideos
                .AsNoTracking()
                .Where(v => v.PlaceId == id)
                .OrderBy(v => v.SortOrder)
                .ThenBy(v => v.Id)
                .ToListAsync(cancellationToken);

            return Results.Ok(videos.Select(PlaceVideoDto.FromEntity).ToList());
        })
        .WithName("AdminGetPlaceVideos");

        group.MapPost("/places/{id}/videos/upload", async (
            string id,
            HttpRequest httpRequest,
            AppDbContext dbContext,
            LocalVideoStorageService videoStorageService,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            if (!httpRequest.HasFormContentType)
            {
                return Results.BadRequest(new { message = "İstek multipart/form-data formatında olmalıdır." });
            }

            var place = await dbContext.HistoricalPlaces
                .Include(p => p.Videos)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            var form = await httpRequest.ReadFormAsync(cancellationToken);
            if (form.Files.Count == 0)
            {
                return Results.BadRequest(new { message = "En az bir video dosyası seçmelisiniz." });
            }

            if (place.Videos.Count + form.Files.Count > SubmissionLimits.MaxVideosPerPlace)
            {
                return Results.BadRequest(new { message = $"Bir mekan için en fazla {SubmissionLimits.MaxVideosPerPlace} video eklenebilir." });
            }

            var titles = form["title"];
            var captions = form["caption"];
            var durations = form["durationSeconds"];

            var resolvedMetadata = new List<(string Title, string Caption, double? DurationSeconds)>(form.Files.Count);
            for (var i = 0; i < form.Files.Count; i++)
            {
                var file = form.Files[i];
                var rawTitle = i < titles.Count
                    ? titles[i]?.Trim()
                    : (titles.Count == 1 ? titles[0]?.Trim() : null);
                var fallbackTitle = Path.GetFileNameWithoutExtension(file.FileName)?.Trim();
                var title = string.IsNullOrWhiteSpace(rawTitle) ? (string.IsNullOrWhiteSpace(fallbackTitle) ? "Video" : fallbackTitle) : rawTitle;

                var titleError = SubmissionLimits.ValidateVideoTitle(title);
                if (titleError is not null)
                {
                    return Results.BadRequest(new { message = titleError });
                }

                var rawCaption = i < captions.Count
                    ? captions[i]
                    : (captions.Count == 1 ? captions[0] : string.Empty);
                var captionError = SubmissionLimits.ValidateVideoCaption(rawCaption);
                if (captionError is not null)
                {
                    return Results.BadRequest(new { message = captionError });
                }

                double? durationSeconds = null;
                var rawDuration = i < durations.Count
                    ? durations[i]?.Trim()
                    : (durations.Count == 1 ? durations[0]?.Trim() : null);
                if (!string.IsNullOrWhiteSpace(rawDuration) &&
                    double.TryParse(rawDuration.Replace(',', '.'), NumberStyles.Float, CultureInfo.InvariantCulture, out var parsedDuration) &&
                    !double.IsNaN(parsedDuration) &&
                    !double.IsInfinity(parsedDuration) &&
                    parsedDuration > 0)
                {
                    durationSeconds = Math.Round(Math.Clamp(parsedDuration, 0.1, 86_400.0), 2);
                }

                resolvedMetadata.Add((title, rawCaption?.Trim() ?? string.Empty, durationSeconds));
            }

            var nextSortOrder = place.Videos.Count == 0 ? 1 : place.Videos.Max(v => v.SortOrder) + 1;
            var addedVideos = new List<PlaceVideo>(form.Files.Count);
            var now = DateTime.UtcNow;

            for (var i = 0; i < form.Files.Count; i++)
            {
                var file = form.Files[i];
                var (relativeUrl, contentType, fileSizeBytes, error) =
                    await videoStorageService.SavePlaceVideoAsync(place.Id, file, cancellationToken);

                if (error is not null || relativeUrl is null)
                {
                    foreach (var saved in addedVideos)
                    {
                        videoStorageService.TryDeleteLocalFile(saved.VideoUrl);
                    }

                    return Results.BadRequest(new { message = error ?? "Video kaydedilemedi." });
                }

                var (title, caption, durationSeconds) = resolvedMetadata[i];
                var video = new PlaceVideo
                {
                    PlaceId = place.Id,
                    Title = title,
                    VideoUrl = relativeUrl,
                    Caption = caption,
                    DurationSeconds = durationSeconds,
                    FileSizeBytes = fileSizeBytes,
                    ContentType = contentType,
                    SortOrder = nextSortOrder++,
                    CreatedAtUtc = now
                };

                place.Videos.Add(video);
                addedVideos.Add(video);
            }

            place.UpdatedAtUtc = now;
            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Video,
                Action: "Video.Uploaded",
                Summary: $"'{place.Name}' mekanına {addedVideos.Count} video yüklendi.",
                Level: AuditLogLevel.Info,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new
                {
                    count = addedVideos.Count,
                    videoUrls = addedVideos.Select(v => v.VideoUrl).ToList(),
                    totalBytes = addedVideos.Sum(v => v.FileSizeBytes ?? 0)
                },
                StatusCode: StatusCodes.Status201Created));

            try
            {
                await dbContext.SaveChangesAsync(cancellationToken);
            }
            catch
            {
                foreach (var saved in addedVideos)
                {
                    videoStorageService.TryDeleteLocalFile(saved.VideoUrl);
                }

                throw;
            }

            return Results.Created(
                $"/api/admin/places/{place.Id}/videos",
                addedVideos.Select(PlaceVideoDto.FromEntity).ToList());
        })
        .RequireRateLimiting("video-upload")
        .WithMetadata(new RequestSizeLimitAttribute(maxVideoRequestBytes))
        .WithMetadata(new RequestFormLimitsAttribute { MultipartBodyLengthLimit = maxVideoRequestBytes })
        .DisableAntiforgery()
        .WithName("AdminUploadPlaceVideos");

        group.MapPost("/places/{id}/videos/external", async (
            string id,
            AdminAddExternalVideoRequest request,
            AppDbContext dbContext,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var titleError = SubmissionLimits.ValidateVideoTitle(request.Title);
            if (titleError is not null)
            {
                return Results.BadRequest(new { message = titleError });
            }

            var urlError = SubmissionLimits.ValidateExternalVideoUrl(request.VideoUrl, out var normalizedUrl);
            if (urlError is not null)
            {
                return Results.BadRequest(new { message = urlError });
            }

            var captionError = SubmissionLimits.ValidateVideoCaption(request.Caption);
            if (captionError is not null)
            {
                return Results.BadRequest(new { message = captionError });
            }

            double? durationSeconds = null;
            if (request.DurationSeconds.HasValue &&
                !double.IsNaN(request.DurationSeconds.Value) &&
                !double.IsInfinity(request.DurationSeconds.Value) &&
                request.DurationSeconds.Value > 0)
            {
                durationSeconds = Math.Round(Math.Clamp(request.DurationSeconds.Value, 0.1, 86_400.0), 2);
            }

            var place = await dbContext.HistoricalPlaces
                .Include(p => p.Videos)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            if (place.Videos.Count >= SubmissionLimits.MaxVideosPerPlace)
            {
                return Results.BadRequest(new { message = $"Bir mekan için en fazla {SubmissionLimits.MaxVideosPerPlace} video eklenebilir." });
            }

            var nextSortOrder = place.Videos.Count == 0 ? 1 : place.Videos.Max(v => v.SortOrder) + 1;
            var now = DateTime.UtcNow;
            var video = new PlaceVideo
            {
                PlaceId = place.Id,
                Title = request.Title.Trim(),
                VideoUrl = normalizedUrl,
                Caption = request.Caption?.Trim() ?? string.Empty,
                DurationSeconds = durationSeconds,
                SortOrder = nextSortOrder,
                CreatedAtUtc = now
            };

            place.Videos.Add(video);
            place.UpdatedAtUtc = now;
            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Video,
                Action: "Video.ExternalAdded",
                Summary: $"'{place.Name}' mekanına harici video eklendi: '{video.Title}'.",
                Level: AuditLogLevel.Info,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new { title = video.Title, videoUrl = video.VideoUrl, sortOrder = video.SortOrder },
                StatusCode: StatusCodes.Status201Created));

            await dbContext.SaveChangesAsync(cancellationToken);

            return Results.Created(
                $"/api/admin/places/{place.Id}/videos/{video.Id}",
                PlaceVideoDto.FromEntity(video));
        })
        .WithName("AdminAddExternalVideo");

        group.MapPut("/places/{id}/videos/{videoId:int}", async (
            string id,
            int videoId,
            AdminUpdateVideoRequest request,
            AppDbContext dbContext,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var place = await dbContext.HistoricalPlaces
                .Include(p => p.Videos)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            var video = place.Videos.FirstOrDefault(v => v.Id == videoId);
            if (video is null)
            {
                return Results.NotFound(new { message = "Video bulunamadı." });
            }

            if (request.Title is not null)
            {
                var titleError = SubmissionLimits.ValidateVideoTitle(request.Title);
                if (titleError is not null)
                {
                    return Results.BadRequest(new { message = titleError });
                }

                video.Title = request.Title.Trim();
            }

            if (request.Caption is not null)
            {
                var captionError = SubmissionLimits.ValidateVideoCaption(request.Caption);
                if (captionError is not null)
                {
                    return Results.BadRequest(new { message = captionError });
                }

                video.Caption = request.Caption.Trim();
            }

            if (request.DurationSeconds.HasValue &&
                !double.IsNaN(request.DurationSeconds.Value) &&
                !double.IsInfinity(request.DurationSeconds.Value) &&
                request.DurationSeconds.Value > 0)
            {
                video.DurationSeconds = Math.Round(Math.Clamp(request.DurationSeconds.Value, 0.1, 86_400.0), 2);
            }

            if (request.SortOrder.HasValue && request.SortOrder.Value > 0)
            {
                video.SortOrder = request.SortOrder.Value;
            }

            var now = DateTime.UtcNow;
            video.UpdatedAtUtc = now;
            place.UpdatedAtUtc = now;
            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Video,
                Action: "Video.Updated",
                Summary: $"'{place.Name}' mekanının videosu (#{video.Id}) güncellendi.",
                Level: AuditLogLevel.Info,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new { videoId = video.Id, title = video.Title, caption = video.Caption, sortOrder = video.SortOrder },
                StatusCode: StatusCodes.Status200OK));

            await dbContext.SaveChangesAsync(cancellationToken);

            return Results.Ok(PlaceVideoDto.FromEntity(video));
        })
        .WithName("AdminUpdatePlaceVideo");

        group.MapDelete("/places/{id}/videos/{videoId:int}", async (
            string id,
            int videoId,
            AppDbContext dbContext,
            LocalVideoStorageService videoStorageService,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var place = await dbContext.HistoricalPlaces
                .Include(p => p.Videos)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            var video = place.Videos.FirstOrDefault(v => v.Id == videoId);
            if (video is null)
            {
                return Results.NotFound(new { message = "Video bulunamadı." });
            }

            var videoUrl = video.VideoUrl;
            var videoTitle = video.Title;

            dbContext.PlaceVideos.Remove(video);
            place.UpdatedAtUtc = DateTime.UtcNow;
            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Video,
                Action: "Video.Deleted",
                Summary: $"'{place.Name}' mekanından video (#{video.Id}) silindi.",
                Level: AuditLogLevel.Warning,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new { videoId = video.Id, title = videoTitle, videoUrl },
                StatusCode: StatusCodes.Status204NoContent));

            await dbContext.SaveChangesAsync(cancellationToken);
            videoStorageService.TryDeleteLocalFile(videoUrl);

            return Results.NoContent();
        })
        .WithName("AdminDeletePlaceVideo");

        group.MapPost("/submissions/{id}/approve", async (
            string id,
            ApproveSubmissionRequest? request,
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            AuditLogService auditLogService,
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
                .Include(p => p.Videos)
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

            var previousStatus = place.Status;
            place.Status = ModerationStatus.Approved;
            place.RejectionReason = null;
            place.ReviewedByUserId = adminId;
            place.ReviewedByDisplayName = principal.FindFirstValue(ClaimTypes.Name);
            place.ReviewedAtUtc = DateTime.UtcNow;
            place.UpdatedAtUtc = DateTime.UtcNow;

            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Place,
                Action: "Place.Approved",
                Summary: $"'{place.Name}' mekanı onaylandı (Durak #{place.StopNumber}).",
                Level: AuditLogLevel.Info,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new { previousStatus = previousStatus.ToString(), stopNumber = place.StopNumber },
                StatusCode: StatusCodes.Status200OK));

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
            AuditLogService auditLogService,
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

            if (request.Reason.Trim().Length > SubmissionLimits.MaxRejectionReasonLength)
            {
                return Results.BadRequest(new { message = $"Red gerekçesi en fazla {SubmissionLimits.MaxRejectionReasonLength} karakter olabilir." });
            }

            var place = await dbContext.HistoricalPlaces
                .Include(p => p.City)
                .Include(p => p.SubmittedByUser)
                .Include(p => p.ReviewedByUser)
                .Include(p => p.Photos)
                .Include(p => p.Videos)
                .Include(p => p.Sources)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            var previousStatus = place.Status;
            place.Status = ModerationStatus.Rejected;
            place.RejectionReason = request.Reason.Trim();
            place.ReviewedByUserId = adminId;
            place.ReviewedByDisplayName = principal.FindFirstValue(ClaimTypes.Name);
            place.ReviewedAtUtc = DateTime.UtcNow;
            place.UpdatedAtUtc = DateTime.UtcNow;

            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Place,
                Action: "Place.Rejected",
                Summary: $"'{place.Name}' mekan önerisi reddedildi.",
                Level: AuditLogLevel.Warning,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new { previousStatus = previousStatus.ToString(), reason = place.RejectionReason },
                StatusCode: StatusCodes.Status200OK));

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
            LocalVideoStorageService videoStorageService,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var place = await dbContext.HistoricalPlaces
                .Include(p => p.Photos)
                .Include(p => p.Videos)
                .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{id}' kaydı bulunamadı." });
            }

            var photoPaths = place.Photos.Select(p => p.AssetPath).ToList();
            var videoPaths = place.Videos.Select(v => v.VideoUrl).ToList();

            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Place,
                Action: "Place.Deleted",
                Summary: $"'{place.Name}' mekan kaydı kalıcı olarak silindi.",
                Level: AuditLogLevel.Warning,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new
                {
                    name = place.Name,
                    cityId = place.CityId,
                    status = place.Status.ToString(),
                    deletedPhotoCount = photoPaths.Count,
                    deletedVideoCount = videoPaths.Count
                },
                StatusCode: StatusCodes.Status204NoContent));

            dbContext.HistoricalPlaces.Remove(place);
            await dbContext.SaveChangesAsync(cancellationToken);

            foreach (var path in photoPaths)
            {
                storageService.TryDeleteLocalFile(path);
            }

            foreach (var path in videoPaths)
            {
                videoStorageService.TryDeleteLocalFile(path);
            }

            return Results.NoContent();
        })
        .WithName("AdminDeletePlace");

        group.MapGet("/users", async (
            string? search,
            string? role,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var query = dbContext.Users.AsNoTracking().AsQueryable();

            if (!string.IsNullOrWhiteSpace(role))
            {
                if (!TryParseEnumName<UserRole>(role, out var parsedRole))
                {
                    return Results.BadRequest(new { message = "Geçersiz rol filtresi. 'User' veya 'Admin' kullanın." });
                }

                query = query.Where(u => u.Role == parsedRole);
            }

            if (!string.IsNullOrWhiteSpace(search))
            {
                var term = search.Trim().ToLowerInvariant();
                query = query.Where(u =>
                    u.Email.ToLower().Contains(term) ||
                    u.DisplayName.ToLower().Contains(term));
            }

            var users = await query
                .OrderByDescending(u => u.CreatedAtUtc)
                .Select(u => new AdminUserDto(
                    u.Id,
                    u.Email,
                    u.DisplayName,
                    u.Role.ToString(),
                    u.CreatedAtUtc,
                    u.SubmittedPlaces.Count
                ))
                .ToListAsync(cancellationToken);

            return Results.Ok(users);
        })
        .WithName("AdminGetUsers");

        group.MapPost("/users/{userId:guid}/role", async (
            Guid userId,
            UpdateUserRoleRequest request,
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            if (!TryParseEnumName<UserRole>(request.Role, out var newRole))
            {
                return Results.BadRequest(new { message = "Geçersiz rol. 'User' veya 'Admin' olmalıdır." });
            }

            if (Guid.TryParse(principal.FindFirstValue(ClaimTypes.NameIdentifier), out var currentAdminId) &&
                currentAdminId == userId &&
                newRole != UserRole.Admin)
            {
                return Results.BadRequest(new { message = "Kendi admin yetkinizi kaldıramazsınız." });
            }

            var user = await dbContext.Users
                .FirstOrDefaultAsync(u => u.Id == userId, cancellationToken);

            if (user is null)
            {
                return Results.NotFound(new { message = "Kullanıcı bulunamadı." });
            }

            var oldRole = user.Role;
            user.Role = newRole;
            user.SecurityStamp = Guid.NewGuid().ToString("N");

            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.User,
                Action: "User.RoleChanged",
                Summary: $"'{user.Email}' kullanıcısının rolü {oldRole} -> {newRole} olarak değiştirildi.",
                Level: AuditLogLevel.Warning,
                TargetType: "User",
                TargetId: user.Id.ToString(),
                TargetDisplayName: user.Email,
                Details: new { oldRole = oldRole.ToString(), newRole = newRole.ToString() },
                StatusCode: StatusCodes.Status200OK));

            await dbContext.SaveChangesAsync(cancellationToken);

            return Results.Ok(UserProfileDto.FromEntity(user));
        })
        .WithName("AdminUpdateUserRole");

        group.MapDelete("/users/{userId:guid}", async (
            Guid userId,
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            LocalPhotoStorageService storageService,
            LocalVideoStorageService videoStorageService,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            if (Guid.TryParse(principal.FindFirstValue(ClaimTypes.NameIdentifier), out var currentAdminId) &&
                currentAdminId == userId)
            {
                return Results.BadRequest(new { message = "Kendi hesabınızı bu ekrandan silemezsiniz." });
            }

            var user = await dbContext.Users
                .FirstOrDefaultAsync(u => u.Id == userId, cancellationToken);

            if (user is null)
            {
                return Results.NotFound(new { message = "Kullanıcı bulunamadı." });
            }

            if (user.Role == UserRole.Admin)
            {
                var otherAdminExists = await dbContext.Users
                    .AnyAsync(u => u.Role == UserRole.Admin && u.Id != user.Id, cancellationToken);

                if (!otherAdminExists)
                {
                    return Results.BadRequest(new { message = "Sistemdeki son yönetici hesabı silinemez." });
                }
            }

            var submissionCount = await dbContext.HistoricalPlaces
                .CountAsync(p => p.SubmittedByUserId == user.Id, cancellationToken);

            var (orphanPhotoPaths, orphanVideoPaths) = await AuthEndpoints.PreserveUserHistoryBeforeDeleteAsync(dbContext, user, cancellationToken);

            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.User,
                Action: "User.Deleted",
                Summary: $"'{user.Email}' kullanıcısının hesabı kalıcı olarak silindi.",
                Level: AuditLogLevel.Warning,
                TargetType: "User",
                TargetId: user.Id.ToString(),
                TargetDisplayName: user.Email,
                Details: new
                {
                    email = user.Email,
                    displayName = user.DisplayName,
                    role = user.Role.ToString(),
                    submissionCount
                },
                StatusCode: StatusCodes.Status204NoContent));

            dbContext.Users.Remove(user);
            await dbContext.SaveChangesAsync(cancellationToken);

            foreach (var path in orphanPhotoPaths)
            {
                storageService.TryDeleteLocalFile(path);
            }

            foreach (var path in orphanVideoPaths)
            {
                videoStorageService.TryDeleteLocalFile(path);
            }

            return Results.NoContent();
        })
        .WithName("AdminDeleteUser");

        group.MapPut("/cities/{id:int}", async (
            int id,
            UpdateCityRequest request,
            AppDbContext dbContext,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var name = request.Name?.Trim() ?? string.Empty;
            var slug = request.Slug?.Trim().ToLowerInvariant() ?? string.Empty;

            if (string.IsNullOrWhiteSpace(name) || name.Length > 100)
            {
                return Results.BadRequest(new { message = "İl adı zorunludur ve en fazla 100 karakter olabilir." });
            }

            if (string.IsNullOrWhiteSpace(slug) || slug.Length > 100)
            {
                return Results.BadRequest(new { message = "Slug zorunludur ve en fazla 100 karakter olabilir." });
            }

            if (request.Latitude is < -90 or > 90 || request.Longitude is < -180 or > 180)
            {
                return Results.BadRequest(new { message = "Geçerli enlem (-90..90) ve boylam (-180..180) değerleri giriniz." });
            }

            var city = await dbContext.Cities
                .Include(c => c.Places)
                .FirstOrDefaultAsync(c => c.Id == id, cancellationToken);

            if (city is null)
            {
                return Results.NotFound(new { message = $"'{id}' il kaydı bulunamadı." });
            }

            var slugExists = await dbContext.Cities
                .AnyAsync(c => c.Id != id && c.Slug == slug, cancellationToken);
            if (slugExists)
            {
                return Results.Conflict(new { message = $"'{slug}' slug değeri başka bir il tarafından kullanılıyor." });
            }

            var oldName = city.Name;
            var oldSlug = city.Slug;
            var oldLat = city.Latitude;
            var oldLng = city.Longitude;

            city.Name = name;
            city.Slug = slug;
            city.Latitude = request.Latitude;
            city.Longitude = request.Longitude;

            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.City,
                Action: "City.Updated",
                Summary: $"'{city.Name}' (#{city.Id}) şehir bilgisi güncellendi.",
                Level: AuditLogLevel.Info,
                TargetType: "City",
                TargetId: city.Id.ToString(),
                TargetDisplayName: city.Name,
                Details: new
                {
                    oldName,
                    newName = city.Name,
                    oldSlug,
                    newSlug = city.Slug,
                    oldLat,
                    oldLng,
                    newLat = city.Latitude,
                    newLng = city.Longitude
                },
                StatusCode: StatusCodes.Status200OK));

            await dbContext.SaveChangesAsync(cancellationToken);

            return Results.Ok(new CityDto(
                city.Id,
                city.Name,
                city.Slug,
                city.Latitude,
                city.Longitude,
                city.Places.Count(p => p.Status == ModerationStatus.Approved)
            ));
        })
        .WithName("AdminUpdateCity");

        return app;
    }

    private static bool TryParseEnumName<TEnum>(string? raw, out TEnum value)
        where TEnum : struct, Enum
    {
        var trimmed = raw?.Trim();
        if (string.IsNullOrWhiteSpace(trimmed) || int.TryParse(trimmed, out _))
        {
            value = default;
            return false;
        }

        return Enum.TryParse(trimmed, ignoreCase: true, out value) && Enum.IsDefined(value);
    }
}
