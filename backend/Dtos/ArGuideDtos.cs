using backend.Models;

namespace backend.Dtos;

public record ArAudioTrackDto(
    int Id,
    string Title,
    string? Description,
    string AudioUrl,
    double? DurationSeconds,
    long? FileSizeBytes,
    string? ContentType,
    DateTime CreatedAtUtc,
    int AssignedPlaceCount = 0
)
{
    public static ArAudioTrackDto FromEntity(ArAudioTrack track, int assignedPlaceCount = 0) =>
        new(
            Id: track.Id,
            Title: track.Title,
            Description: track.Description,
            AudioUrl: track.AudioUrl,
            DurationSeconds: track.DurationSeconds,
            FileSizeBytes: track.FileSizeBytes,
            ContentType: track.ContentType,
            CreatedAtUtc: track.CreatedAtUtc,
            AssignedPlaceCount: assignedPlaceCount
        );
}

public record ArFocusCueDto(
    int Id,
    double StartSeconds,
    double? EndSeconds,
    string Title,
    string? InstructionText,
    string TargetType,
    string? TargetPlaceId,
    string? TargetPlaceName,
    double? Latitude,
    double? Longitude,
    double HeightMeters,
    string? AccentColorHex,
    int SortOrder
)
{
    public static ArFocusCueDto FromEntity(ArFocusCue cue)
    {
        var isPlaceTarget = string.Equals(cue.TargetType, "place", StringComparison.OrdinalIgnoreCase) &&
                            cue.TargetPlace is not null;

        return new ArFocusCueDto(
            Id: cue.Id,
            StartSeconds: cue.StartSeconds,
            EndSeconds: cue.EndSeconds,
            Title: cue.Title,
            InstructionText: cue.InstructionText,
            TargetType: string.Equals(cue.TargetType, "place", StringComparison.OrdinalIgnoreCase)
                ? "place"
                : "customPoint",
            TargetPlaceId: cue.TargetPlaceId,
            TargetPlaceName: cue.TargetPlace?.Name,
            Latitude: isPlaceTarget ? cue.TargetPlace!.Latitude : cue.Latitude,
            Longitude: isPlaceTarget ? cue.TargetPlace!.Longitude : cue.Longitude,
            HeightMeters: isPlaceTarget ? cue.TargetPlace!.ArHeightMeters : cue.HeightMeters,
            AccentColorHex: cue.AccentColorHex,
            SortOrder: cue.SortOrder
        );
    }
}

public record AdminArPlaceGuideDto(
    string PlaceId,
    string PlaceName,
    double PlaceLatitude,
    double PlaceLongitude,
    bool ArEnabled,
    int ArTriggerRadiusMeters,
    double ArHeightMeters,
    string? ArShortGuide,
    int? ArAudioTrackId,
    bool ArAudioAutoPlay,
    ArAudioTrackDto? ArAudioTrack,
    IReadOnlyList<ArFocusCueDto> FocusCues
)
{
    public static AdminArPlaceGuideDto FromEntity(HistoricalPlace place) =>
        new(
            PlaceId: place.Id,
            PlaceName: place.Name,
            PlaceLatitude: place.Latitude,
            PlaceLongitude: place.Longitude,
            ArEnabled: place.ArEnabled,
            ArTriggerRadiusMeters: place.ArTriggerRadiusMeters,
            ArHeightMeters: place.ArHeightMeters,
            ArShortGuide: place.ArShortGuide,
            ArAudioTrackId: place.ArAudioTrackId,
            ArAudioAutoPlay: place.ArAudioAutoPlay,
            ArAudioTrack: place.ArAudioTrack is null ? null : ArAudioTrackDto.FromEntity(place.ArAudioTrack),
            FocusCues: place.ArFocusCues
                .OrderBy(c => c.StartSeconds)
                .ThenBy(c => c.SortOrder)
                .Select(ArFocusCueDto.FromEntity)
                .ToList()
        );
}

public record CreateExternalAudioTrackRequest(
    string Title,
    string AudioUrl,
    string? Description = null,
    double? DurationSeconds = null
);

public record UpdateAudioTrackRequest(
    string Title,
    string? Description = null,
    double? DurationSeconds = null
);

public record ArFocusCueInput(
    double StartSeconds,
    double? EndSeconds,
    string Title,
    string? InstructionText,
    string TargetType,
    string? TargetPlaceId,
    double? Latitude,
    double? Longitude,
    double? HeightMeters,
    string? AccentColorHex
);

public record UpdatePlaceArGuideRequest(
    bool ArEnabled,
    int ArTriggerRadiusMeters,
    double ArHeightMeters,
    string? ArShortGuide,
    int? ArAudioTrackId,
    bool ArAudioAutoPlay,
    IReadOnlyList<ArFocusCueInput> FocusCues
);
