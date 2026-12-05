using System.Globalization;
using System.Text.RegularExpressions;
using backend.Data;
using backend.Dtos;
using backend.Models;
using backend.Services;
using Microsoft.EntityFrameworkCore;

namespace backend.Endpoints;

public static class AdminArEndpoints
{
    private const int MaxCuesPerPlace = 100;
    private static readonly Regex HexColorRegex = new(@"^#(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$", RegexOptions.Compiled);

    public static IEndpointRouteBuilder MapAdminArEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/admin/ar")
            .WithTags("Admin AR")
            .RequireAuthorization(policy => policy.RequireRole(UserRole.Admin.ToString()));

        // --- Ortak Ses Kütüphanesi ---

        group.MapGet("/audio-tracks", async (
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var tracks = await dbContext.ArAudioTracks
                .AsNoTracking()
                .Select(t => new
                {
                    Track = t,
                    AssignedCount = t.Places.Count
                })
                .OrderByDescending(x => x.Track.CreatedAtUtc)
                .ToListAsync(cancellationToken);

            var dtos = tracks
                .Select(x => ArAudioTrackDto.FromEntity(x.Track, x.AssignedCount))
                .ToList();

            return Results.Ok(dtos);
        })
        .WithName("AdminGetArAudioTracks");

        group.MapPost("/audio-tracks/upload", async (
            HttpRequest httpRequest,
            AppDbContext dbContext,
            LocalAudioStorageService audioStorageService,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            if (!httpRequest.HasFormContentType)
            {
                return Results.BadRequest(new { message = "multipart/form-data formatında ses dosyası gönderilmelidir." });
            }

            var form = await httpRequest.ReadFormAsync(cancellationToken);
            var file = form.Files.GetFile("file") ?? form.Files.FirstOrDefault();
            if (file is null)
            {
                return Results.BadRequest(new { message = "Yüklenecek ses dosyası bulunamadı." });
            }

            var rawTitle = form["title"].FirstOrDefault()?.Trim();
            var fallbackTitle = Path.GetFileNameWithoutExtension(file.FileName)?.Trim();
            var title = string.IsNullOrWhiteSpace(rawTitle) ? (fallbackTitle ?? "Ses Kaydı") : rawTitle;
            if (title.Length > 200)
            {
                return Results.BadRequest(new { message = "Ses kaydı başlığı en fazla 200 karakter olabilir." });
            }

            var description = form["description"].FirstOrDefault()?.Trim();
            if (description is { Length: > 1000 })
            {
                return Results.BadRequest(new { message = "Açıklama en fazla 1000 karakter olabilir." });
            }

            double? durationSeconds = null;
            var rawDuration = form["durationSeconds"].FirstOrDefault()?.Trim();
            if (!string.IsNullOrWhiteSpace(rawDuration) &&
                double.TryParse(rawDuration.Replace(',', '.'), NumberStyles.Float, CultureInfo.InvariantCulture, out var parsedDuration) &&
                !double.IsNaN(parsedDuration) &&
                !double.IsInfinity(parsedDuration) &&
                parsedDuration > 0)
            {
                durationSeconds = Math.Round(Math.Clamp(parsedDuration, 0.1, 86_400.0), 2);
            }

            var (relativeUrl, contentType, fileSizeBytes, uploadError) =
                await audioStorageService.SaveAudioAsync(file, cancellationToken);

            if (uploadError is not null || relativeUrl is null)
            {
                return Results.BadRequest(new { message = uploadError ?? "Ses dosyası yüklenemedi." });
            }

            var track = new ArAudioTrack
            {
                Title = title,
                Description = string.IsNullOrWhiteSpace(description) ? null : description,
                AudioUrl = relativeUrl,
                DurationSeconds = durationSeconds,
                FileSizeBytes = fileSizeBytes,
                ContentType = contentType,
                CreatedAtUtc = DateTime.UtcNow
            };

            dbContext.ArAudioTracks.Add(track);
            await dbContext.SaveChangesAsync(cancellationToken);

            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Place,
                Action: "ArAudioTrack.Uploaded",
                Summary: $"AR ses kaydı yüklendi: '{track.Title}'.",
                Level: AuditLogLevel.Info,
                TargetType: "ArAudioTrack",
                TargetId: track.Id.ToString(CultureInfo.InvariantCulture),
                TargetDisplayName: track.Title,
                Details: new { track.AudioUrl, track.FileSizeBytes, track.DurationSeconds },
                StatusCode: StatusCodes.Status201Created));
            await dbContext.SaveChangesAsync(cancellationToken);

            return Results.Created($"/api/admin/ar/audio-tracks/{track.Id}", ArAudioTrackDto.FromEntity(track));
        })
        .DisableAntiforgery()
        .WithName("AdminUploadArAudioTrack");

        group.MapPost("/audio-tracks/external", async (
            CreateExternalAudioTrackRequest request,
            AppDbContext dbContext,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var title = request.Title?.Trim() ?? string.Empty;
            if (string.IsNullOrWhiteSpace(title) || title.Length > 200)
            {
                return Results.BadRequest(new { message = "Ses kaydı başlığı zorunludur ve en fazla 200 karakter olabilir." });
            }

            var url = request.AudioUrl?.Trim() ?? string.Empty;
            if (string.IsNullOrWhiteSpace(url) || url.Length > 500 ||
                !Uri.TryCreate(url, UriKind.Absolute, out var parsedUri) ||
                (parsedUri.Scheme != Uri.UriSchemeHttp && parsedUri.Scheme != Uri.UriSchemeHttps))
            {
                return Results.BadRequest(new { message = "Geçerli bir http:// veya https:// ses URL'si girilmelidir." });
            }

            var description = request.Description?.Trim();
            if (description is { Length: > 1000 })
            {
                return Results.BadRequest(new { message = "Açıklama en fazla 1000 karakter olabilir." });
            }

            double? durationSeconds = null;
            if (request.DurationSeconds.HasValue &&
                !double.IsNaN(request.DurationSeconds.Value) &&
                !double.IsInfinity(request.DurationSeconds.Value) &&
                request.DurationSeconds.Value > 0)
            {
                durationSeconds = Math.Round(Math.Clamp(request.DurationSeconds.Value, 0.1, 86_400.0), 2);
            }

            var track = new ArAudioTrack
            {
                Title = title,
                Description = string.IsNullOrWhiteSpace(description) ? null : description,
                AudioUrl = parsedUri.ToString(),
                DurationSeconds = durationSeconds,
                CreatedAtUtc = DateTime.UtcNow
            };

            dbContext.ArAudioTracks.Add(track);
            await dbContext.SaveChangesAsync(cancellationToken);

            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Place,
                Action: "ArAudioTrack.ExternalCreated",
                Summary: $"Harici AR ses kaydı eklendi: '{track.Title}'.",
                Level: AuditLogLevel.Info,
                TargetType: "ArAudioTrack",
                TargetId: track.Id.ToString(CultureInfo.InvariantCulture),
                TargetDisplayName: track.Title,
                Details: new { track.AudioUrl, track.DurationSeconds },
                StatusCode: StatusCodes.Status201Created));
            await dbContext.SaveChangesAsync(cancellationToken);

            return Results.Created($"/api/admin/ar/audio-tracks/{track.Id}", ArAudioTrackDto.FromEntity(track));
        })
        .WithName("AdminCreateExternalArAudioTrack");

        group.MapPut("/audio-tracks/{id:int}", async (
            int id,
            UpdateAudioTrackRequest request,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var track = await dbContext.ArAudioTracks
                .FirstOrDefaultAsync(t => t.Id == id, cancellationToken);

            if (track is null)
            {
                return Results.NotFound(new { message = $"#{id} numaralı ses kaydı bulunamadı." });
            }

            var title = request.Title?.Trim() ?? string.Empty;
            if (string.IsNullOrWhiteSpace(title) || title.Length > 200)
            {
                return Results.BadRequest(new { message = "Ses kaydı başlığı zorunludur ve en fazla 200 karakter olabilir." });
            }

            var description = request.Description?.Trim();
            if (description is { Length: > 1000 })
            {
                return Results.BadRequest(new { message = "Açıklama en fazla 1000 karakter olabilir." });
            }

            track.Title = title;
            track.Description = string.IsNullOrWhiteSpace(description) ? null : description;
            if (request.DurationSeconds.HasValue &&
                !double.IsNaN(request.DurationSeconds.Value) &&
                !double.IsInfinity(request.DurationSeconds.Value) &&
                request.DurationSeconds.Value > 0)
            {
                track.DurationSeconds = Math.Round(Math.Clamp(request.DurationSeconds.Value, 0.1, 86_400.0), 2);
            }
            track.UpdatedAtUtc = DateTime.UtcNow;

            await dbContext.SaveChangesAsync(cancellationToken);

            var assignedCount = await dbContext.HistoricalPlaces
                .CountAsync(p => p.ArAudioTrackId == track.Id, cancellationToken);

            return Results.Ok(ArAudioTrackDto.FromEntity(track, assignedCount));
        })
        .WithName("AdminUpdateArAudioTrack");

        group.MapDelete("/audio-tracks/{id:int}", async (
            int id,
            AppDbContext dbContext,
            LocalAudioStorageService audioStorageService,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var track = await dbContext.ArAudioTracks
                .FirstOrDefaultAsync(t => t.Id == id, cancellationToken);

            if (track is null)
            {
                return Results.NotFound(new { message = $"#{id} numaralı ses kaydı bulunamadı." });
            }

            var audioUrl = track.AudioUrl;
            var title = track.Title;

            dbContext.ArAudioTracks.Remove(track);
            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Place,
                Action: "ArAudioTrack.Deleted",
                Summary: $"AR ses kaydı silindi: '{title}'.",
                Level: AuditLogLevel.Warning,
                TargetType: "ArAudioTrack",
                TargetId: id.ToString(CultureInfo.InvariantCulture),
                TargetDisplayName: title,
                StatusCode: StatusCodes.Status204NoContent));

            await dbContext.SaveChangesAsync(cancellationToken);
            audioStorageService.TryDeleteLocalFile(audioUrl);

            return Results.NoContent();
        })
        .WithName("AdminDeleteArAudioTrack");

        // --- Mekan AR Ses & Odak Zaman Çizelgesi ---

        group.MapGet("/places/{placeId}/guide", async (
            string placeId,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var place = await dbContext.HistoricalPlaces
                .AsNoTracking()
                .Include(p => p.ArAudioTrack)
                .Include(p => p.ArFocusCues)
                    .ThenInclude(c => c.TargetPlace)
                .FirstOrDefaultAsync(p => p.Id == placeId, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{placeId}' mekanı bulunamadı." });
            }

            return Results.Ok(AdminArPlaceGuideDto.FromEntity(place));
        })
        .WithName("AdminGetPlaceArGuide");

        group.MapPut("/places/{placeId}/guide", async (
            string placeId,
            UpdatePlaceArGuideRequest request,
            AppDbContext dbContext,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var place = await dbContext.HistoricalPlaces
                .Include(p => p.ArAudioTrack)
                .Include(p => p.ArFocusCues)
                .FirstOrDefaultAsync(p => p.Id == placeId, cancellationToken);

            if (place is null)
            {
                return Results.NotFound(new { message = $"'{placeId}' mekanı bulunamadı." });
            }

            if (request.ArTriggerRadiusMeters < 5 || request.ArTriggerRadiusMeters > 5000)
            {
                return Results.BadRequest(new { message = "AR tetikleme yarıçapı 5 ile 5000 metre arasında olmalıdır." });
            }

            if (double.IsNaN(request.ArHeightMeters) || double.IsInfinity(request.ArHeightMeters) ||
                request.ArHeightMeters < 0 || request.ArHeightMeters > 500)
            {
                return Results.BadRequest(new { message = "AR hedef yüksekliği 0 ile 500 metre arasında olmalıdır." });
            }

            if (request.ArShortGuide is { Length: > 600 })
            {
                return Results.BadRequest(new { message = "AR kısa rehber metni en fazla 600 karakter olabilir." });
            }

            ArAudioTrack? assignedTrack = null;
            if (request.ArAudioTrackId.HasValue)
            {
                assignedTrack = await dbContext.ArAudioTracks
                    .FirstOrDefaultAsync(t => t.Id == request.ArAudioTrackId.Value, cancellationToken);

                if (assignedTrack is null)
                {
                    return Results.BadRequest(new { message = $"#{request.ArAudioTrackId.Value} numaralı ses kaydı bulunamadı." });
                }
            }

            var cuesInput = request.FocusCues ?? [];
            if (cuesInput.Count > MaxCuesPerPlace)
            {
                return Results.BadRequest(new { message = $"Bir mekan için en fazla {MaxCuesPerPlace} odak noktası eklenebilir." });
            }

            var targetPlaceIds = cuesInput
                .Where(c => string.Equals(c.TargetType, "place", StringComparison.OrdinalIgnoreCase) &&
                            !string.IsNullOrWhiteSpace(c.TargetPlaceId))
                .Select(c => c.TargetPlaceId!.Trim())
                .Distinct(StringComparer.Ordinal)
                .ToList();

            var targetPlacesMap = targetPlaceIds.Count == 0
                ? new Dictionary<string, HistoricalPlace>(StringComparer.Ordinal)
                : await dbContext.HistoricalPlaces
                    .AsNoTracking()
                    .Where(p => targetPlaceIds.Contains(p.Id))
                    .ToDictionaryAsync(p => p.Id, StringComparer.Ordinal, cancellationToken);

            var validatedCues = new List<ArFocusCue>(cuesInput.Count);
            var orderedInput = cuesInput
                .OrderBy(c => c.StartSeconds)
                .ToList();

            for (var i = 0; i < orderedInput.Count; i++)
            {
                var input = orderedInput[i];
                var cueTitle = input.Title?.Trim() ?? string.Empty;
                if (string.IsNullOrWhiteSpace(cueTitle) || cueTitle.Length > 160)
                {
                    return Results.BadRequest(new { message = $"{i + 1}. odak noktasının başlığı zorunludur (en fazla 160 karakter)." });
                }

                if (double.IsNaN(input.StartSeconds) || double.IsInfinity(input.StartSeconds) ||
                    input.StartSeconds < 0 || input.StartSeconds > 86_400)
                {
                    return Results.BadRequest(new { message = $"'{cueTitle}' için geçersiz başlangıç saniyesi." });
                }

                double? endSeconds = null;
                if (input.EndSeconds.HasValue)
                {
                    if (double.IsNaN(input.EndSeconds.Value) || double.IsInfinity(input.EndSeconds.Value) ||
                        input.EndSeconds.Value <= input.StartSeconds || input.EndSeconds.Value > 86_400)
                    {
                        return Results.BadRequest(new { message = $"'{cueTitle}' için bitiş saniyesi başlangıçtan büyük olmalıdır." });
                    }
                    endSeconds = Math.Round(input.EndSeconds.Value, 2);
                }

                var instruction = input.InstructionText?.Trim();
                if (instruction is { Length: > 400 })
                {
                    return Results.BadRequest(new { message = $"'{cueTitle}' yönlendirme metni en fazla 400 karakter olabilir." });
                }

                var accentHex = input.AccentColorHex?.Trim();
                if (!string.IsNullOrWhiteSpace(accentHex) && !HexColorRegex.IsMatch(accentHex))
                {
                    return Results.BadRequest(new { message = $"'{cueTitle}' için geçersiz renk kodu (örn. #F59E0B)." });
                }

                var isPlaceTarget = string.Equals(input.TargetType, "place", StringComparison.OrdinalIgnoreCase);
                if (isPlaceTarget)
                {
                    var targetId = input.TargetPlaceId?.Trim();
                    if (string.IsNullOrWhiteSpace(targetId) || !targetPlacesMap.TryGetValue(targetId, out var targetPlace))
                    {
                        return Results.BadRequest(new { message = $"'{cueTitle}' için seçilen hedef mekan bulunamadı." });
                    }

                    validatedCues.Add(new ArFocusCue
                    {
                        PlaceId = place.Id,
                        StartSeconds = Math.Round(input.StartSeconds, 2),
                        EndSeconds = endSeconds,
                        Title = cueTitle,
                        InstructionText = string.IsNullOrWhiteSpace(instruction) ? null : instruction,
                        TargetType = "place",
                        TargetPlaceId = targetPlace.Id,
                        Latitude = targetPlace.Latitude,
                        Longitude = targetPlace.Longitude,
                        HeightMeters = targetPlace.ArHeightMeters,
                        AccentColorHex = string.IsNullOrWhiteSpace(accentHex) ? null : accentHex,
                        SortOrder = i + 1
                    });
                }
                else
                {
                    if (!input.Latitude.HasValue || !input.Longitude.HasValue ||
                        double.IsNaN(input.Latitude.Value) || double.IsInfinity(input.Latitude.Value) ||
                        double.IsNaN(input.Longitude.Value) || double.IsInfinity(input.Longitude.Value) ||
                        input.Latitude.Value is < -90 or > 90 ||
                        input.Longitude.Value is < -180 or > 180)
                    {
                        return Results.BadRequest(new { message = $"'{cueTitle}' için geçerli harita koordinatları seçilmelidir." });
                    }

                    var height = input.HeightMeters.HasValue &&
                                 !double.IsNaN(input.HeightMeters.Value) &&
                                 !double.IsInfinity(input.HeightMeters.Value)
                        ? Math.Clamp(input.HeightMeters.Value, 0.0, 500.0)
                        : 2.0;

                    validatedCues.Add(new ArFocusCue
                    {
                        PlaceId = place.Id,
                        StartSeconds = Math.Round(input.StartSeconds, 2),
                        EndSeconds = endSeconds,
                        Title = cueTitle,
                        InstructionText = string.IsNullOrWhiteSpace(instruction) ? null : instruction,
                        TargetType = "customPoint",
                        TargetPlaceId = null,
                        Latitude = input.Latitude.Value,
                        Longitude = input.Longitude.Value,
                        HeightMeters = Math.Round(height, 2),
                        AccentColorHex = string.IsNullOrWhiteSpace(accentHex) ? null : accentHex,
                        SortOrder = i + 1
                    });
                }
            }

            place.ArEnabled = request.ArEnabled;
            place.ArTriggerRadiusMeters = request.ArTriggerRadiusMeters;
            place.ArHeightMeters = Math.Round(request.ArHeightMeters, 2);
            place.ArShortGuide = string.IsNullOrWhiteSpace(request.ArShortGuide) ? null : request.ArShortGuide.Trim();
            place.ArAudioTrackId = assignedTrack?.Id;
            place.ArAudioTrack = assignedTrack;
            place.ArAudioAutoPlay = request.ArAudioAutoPlay;
            place.UpdatedAtUtc = DateTime.UtcNow;

            dbContext.ArFocusCues.RemoveRange(place.ArFocusCues);
            place.ArFocusCues.Clear();
            foreach (var cue in validatedCues)
            {
                place.ArFocusCues.Add(cue);
            }

            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Place,
                Action: "Place.ArGuideUpdated",
                Summary: $"AR ses rehberi ve odak zaman çizelgesi güncellendi: '{place.Name}' ({validatedCues.Count} odak noktası).",
                Level: AuditLogLevel.Info,
                TargetType: "Place",
                TargetId: place.Id,
                TargetDisplayName: place.Name,
                Details: new
                {
                    place.ArEnabled,
                    place.ArTriggerRadiusMeters,
                    place.ArHeightMeters,
                    place.ArAudioTrackId,
                    place.ArAudioAutoPlay,
                    cueCount = validatedCues.Count
                },
                StatusCode: StatusCodes.Status200OK));

            await dbContext.SaveChangesAsync(cancellationToken);

            // TargetPlace navigation'larını doldurup temiz DTO dönelim
            foreach (var cue in place.ArFocusCues)
            {
                if (cue.TargetPlaceId is not null && targetPlacesMap.TryGetValue(cue.TargetPlaceId, out var tp))
                {
                    cue.TargetPlace = tp;
                }
            }

            return Results.Ok(AdminArPlaceGuideDto.FromEntity(place));
        })
        .WithName("AdminUpdatePlaceArGuide");

        return app;
    }
}
