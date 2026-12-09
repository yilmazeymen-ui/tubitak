using backend.Models;

namespace backend.Dtos;

public record PlacePhotoDto(
    string AssetPath,
    string Caption
);

public record PlaceVideoDto(
    int Id,
    string Title,
    string VideoUrl,
    string Caption,
    double? DurationSeconds,
    long? FileSizeBytes,
    string? ContentType,
    int SortOrder
)
{
    public static PlaceVideoDto FromEntity(PlaceVideo video) =>
        new(
            Id: video.Id,
            Title: video.Title,
            VideoUrl: video.VideoUrl,
            Caption: video.Caption,
            DurationSeconds: video.DurationSeconds,
            FileSizeBytes: video.FileSizeBytes,
            ContentType: video.ContentType,
            SortOrder: video.SortOrder
        );
}

public record HistoricalPlaceDto(
    string Id,
    int StopNumber,
    string Name,
    string Subtitle,
    string Category,
    string Era,
    string YearLabel,
    double Latitude,
    double Longitude,
    string SymbolType,
    string ImageFolder,
    IReadOnlyList<PlacePhotoDto> Photos,
    string Summary,
    string History,
    string CulturalNote,
    string Address,
    IReadOnlyList<string> Sources,
    int CityId,
    string CityName,
    string CitySlug,
    bool IsAnonymous,
    string? ContributorName,
    bool ArEnabled = true,
    int ArTriggerRadiusMeters = 150,
    double ArHeightMeters = 2.0,
    string? ArShortGuide = null,
    ArAudioTrackDto? ArAudioTrack = null,
    bool ArAudioAutoPlay = true,
    IReadOnlyList<ArFocusCueDto>? ArFocusCues = null,
    IReadOnlyList<PlaceVideoDto>? Videos = null
)
{
    public static HistoricalPlaceDto FromEntity(HistoricalPlace place) =>
        new(
            Id: place.Id,
            StopNumber: place.StopNumber,
            Name: place.Name,
            Subtitle: place.Subtitle,
            Category: place.Category,
            Era: place.Era,
            YearLabel: place.YearLabel,
            Latitude: place.Latitude,
            Longitude: place.Longitude,
            SymbolType: place.SymbolType,
            ImageFolder: place.ImageFolder,
            Photos: place.Photos
                .OrderBy(photo => photo.SortOrder)
                .Select(photo => new PlacePhotoDto(photo.AssetPath, photo.Caption))
                .ToList(),
            Summary: place.Summary,
            History: place.History,
            CulturalNote: place.CulturalNote,
            Address: place.Address,
            Sources: place.Sources
                .OrderBy(source => source.SortOrder)
                .Select(source => source.Name)
                .ToList(),
            CityId: place.CityId,
            CityName: place.City?.Name ?? string.Empty,
            CitySlug: place.City?.Slug ?? string.Empty,
            IsAnonymous: place.IsAnonymous,
            ContributorName: place.SubmittedByUserId is null &&
                             string.IsNullOrWhiteSpace(place.SubmittedByDisplayName) &&
                             string.IsNullOrWhiteSpace(place.SubmittedByEmail)
                ? null
                : (place.IsAnonymous
                    ? "Anonim"
                    : (place.SubmittedByUser?.DisplayName ?? place.SubmittedByDisplayName)),
            ArEnabled: place.ArEnabled,
            ArTriggerRadiusMeters: place.ArTriggerRadiusMeters,
            ArHeightMeters: place.ArHeightMeters,
            ArShortGuide: place.ArShortGuide,
            ArAudioTrack: place.ArAudioTrack is null ? null : ArAudioTrackDto.FromEntity(place.ArAudioTrack),
            ArAudioAutoPlay: place.ArAudioAutoPlay,
            ArFocusCues: place.ArFocusCues
                .OrderBy(c => c.StartSeconds)
                .ThenBy(c => c.SortOrder)
                .Select(ArFocusCueDto.FromEntity)
                .ToList(),
            Videos: place.Videos
                .OrderBy(v => v.SortOrder)
                .ThenBy(v => v.Id)
                .Select(PlaceVideoDto.FromEntity)
                .ToList()
        );
}

public record NearbyArPlaceDto(
    HistoricalPlaceDto Place,
    double DistanceMeters,
    double BearingDegrees,
    bool IsWithinTriggerRadius
);
