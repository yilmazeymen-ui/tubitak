using backend.Models;

namespace backend.Dtos;

public record ExternalPhotoInput(
    string Url,
    string? Caption
);

public record SubmissionPhotoDto(
    int Id,
    string AssetPath,
    string Caption,
    int SortOrder
);

public record CreatePlaceSubmissionRequest(
    int CityId,
    string Name,
    string Subtitle,
    string Category,
    string Era,
    string YearLabel,
    double Latitude,
    double Longitude,
    string SymbolType,
    string Summary,
    string History,
    string CulturalNote,
    string Address,
    bool IsAnonymous = false,
    IReadOnlyList<string>? Sources = null,
    IReadOnlyList<ExternalPhotoInput>? ExternalPhotos = null
);

public record UpdatePlaceSubmissionRequest(
    int CityId,
    string Name,
    string Subtitle,
    string Category,
    string Era,
    string YearLabel,
    double Latitude,
    double Longitude,
    string SymbolType,
    string Summary,
    string History,
    string CulturalNote,
    string Address,
    bool IsAnonymous,
    IReadOnlyList<string>? Sources = null
);

public record ApproveSubmissionRequest(
    int? StopNumber = null
);

public record RejectSubmissionRequest(
    string Reason
);

public record UpdateUserRoleRequest(
    string Role
);

public record MySubmissionDto(
    string Id,
    int CityId,
    string CityName,
    string CitySlug,
    int StopNumber,
    string Status,
    bool IsAnonymous,
    string? RejectionReason,
    DateTime CreatedAtUtc,
    DateTime? UpdatedAtUtc,
    DateTime? ReviewedAtUtc,
    string Name,
    string Subtitle,
    string Category,
    string Era,
    string YearLabel,
    double Latitude,
    double Longitude,
    string SymbolType,
    string Summary,
    string History,
    string CulturalNote,
    string Address,
    IReadOnlyList<SubmissionPhotoDto> Photos,
    IReadOnlyList<string> Sources,
    IReadOnlyList<PlaceVideoDto>? Videos = null
)
{
    public static MySubmissionDto FromEntity(HistoricalPlace place) =>
        new(
            Id: place.Id,
            CityId: place.CityId,
            CityName: place.City?.Name ?? string.Empty,
            CitySlug: place.City?.Slug ?? string.Empty,
            StopNumber: place.StopNumber,
            Status: place.Status.ToString(),
            IsAnonymous: place.IsAnonymous,
            RejectionReason: place.RejectionReason,
            CreatedAtUtc: place.CreatedAtUtc,
            UpdatedAtUtc: place.UpdatedAtUtc,
            ReviewedAtUtc: place.ReviewedAtUtc,
            Name: place.Name,
            Subtitle: place.Subtitle,
            Category: place.Category,
            Era: place.Era,
            YearLabel: place.YearLabel,
            Latitude: place.Latitude,
            Longitude: place.Longitude,
            SymbolType: place.SymbolType,
            Summary: place.Summary,
            History: place.History,
            CulturalNote: place.CulturalNote,
            Address: place.Address,
            Photos: place.Photos
                .OrderBy(p => p.SortOrder)
                .Select(p => new SubmissionPhotoDto(p.Id, p.AssetPath, p.Caption, p.SortOrder))
                .ToList(),
            Sources: place.Sources
                .OrderBy(s => s.SortOrder)
                .Select(s => s.Name)
                .ToList(),
            Videos: place.Videos
                .OrderBy(v => v.SortOrder)
                .ThenBy(v => v.Id)
                .Select(PlaceVideoDto.FromEntity)
                .ToList()
        );
}

public record AdminSubmissionDto(
    string Id,
    int CityId,
    string CityName,
    string CitySlug,
    int StopNumber,
    string Status,
    bool IsAnonymous,
    Guid? SubmittedByUserId,
    string? SubmittedByDisplayName,
    string? SubmittedByEmail,
    Guid? ReviewedByUserId,
    string? ReviewedByDisplayName,
    string? RejectionReason,
    DateTime CreatedAtUtc,
    DateTime? UpdatedAtUtc,
    DateTime? ReviewedAtUtc,
    string Name,
    string Subtitle,
    string Category,
    string Era,
    string YearLabel,
    double Latitude,
    double Longitude,
    string SymbolType,
    string Summary,
    string History,
    string CulturalNote,
    string Address,
    IReadOnlyList<SubmissionPhotoDto> Photos,
    IReadOnlyList<string> Sources,
    double ArHeightMeters = 2.0,
    bool ArEnabled = true,
    int ArTriggerRadiusMeters = 150,
    string? ArShortGuide = null,
    int? ArAudioTrackId = null,
    bool ArAudioAutoPlay = true,
    int ArFocusCueCount = 0,
    IReadOnlyList<PlaceVideoDto>? Videos = null
)
{
    public static AdminSubmissionDto FromEntity(HistoricalPlace place) =>
        new(
            Id: place.Id,
            CityId: place.CityId,
            CityName: place.City?.Name ?? string.Empty,
            CitySlug: place.City?.Slug ?? string.Empty,
            StopNumber: place.StopNumber,
            Status: place.Status.ToString(),
            IsAnonymous: place.IsAnonymous,
            SubmittedByUserId: place.SubmittedByUserId,
            SubmittedByDisplayName: place.SubmittedByUser?.DisplayName ?? place.SubmittedByDisplayName,
            SubmittedByEmail: place.SubmittedByUser?.Email ?? place.SubmittedByEmail,
            ReviewedByUserId: place.ReviewedByUserId,
            ReviewedByDisplayName: place.ReviewedByUser?.DisplayName ?? place.ReviewedByDisplayName,
            RejectionReason: place.RejectionReason,
            CreatedAtUtc: place.CreatedAtUtc,
            UpdatedAtUtc: place.UpdatedAtUtc,
            ReviewedAtUtc: place.ReviewedAtUtc,
            Name: place.Name,
            Subtitle: place.Subtitle,
            Category: place.Category,
            Era: place.Era,
            YearLabel: place.YearLabel,
            Latitude: place.Latitude,
            Longitude: place.Longitude,
            SymbolType: place.SymbolType,
            Summary: place.Summary,
            History: place.History,
            CulturalNote: place.CulturalNote,
            Address: place.Address,
            Photos: place.Photos
                .OrderBy(p => p.SortOrder)
                .Select(p => new SubmissionPhotoDto(p.Id, p.AssetPath, p.Caption, p.SortOrder))
                .ToList(),
            Sources: place.Sources
                .OrderBy(s => s.SortOrder)
                .Select(s => s.Name)
                .ToList(),
            ArHeightMeters: place.ArHeightMeters,
            ArEnabled: place.ArEnabled,
            ArTriggerRadiusMeters: place.ArTriggerRadiusMeters,
            ArShortGuide: place.ArShortGuide,
            ArAudioTrackId: place.ArAudioTrackId,
            ArAudioAutoPlay: place.ArAudioAutoPlay,
            ArFocusCueCount: place.ArFocusCues.Count,
            Videos: place.Videos
                .OrderBy(v => v.SortOrder)
                .ThenBy(v => v.Id)
                .Select(PlaceVideoDto.FromEntity)
                .ToList()
        );
}
