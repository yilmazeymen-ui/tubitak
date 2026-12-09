using backend.Models;

namespace backend.Dtos;

public record AdminCreatePlaceRequest(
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
    int? StopNumber = null,
    string? Status = null,
    bool IsAnonymous = false,
    IReadOnlyList<string>? Sources = null,
    IReadOnlyList<ExternalPhotoInput>? ExternalPhotos = null,
    double? ArHeightMeters = null
);

public record AdminUpdatePlaceRequest(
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
    int? StopNumber = null,
    string? Status = null,
    IReadOnlyList<string>? Sources = null,
    double? ArHeightMeters = null
);

public record AdminAddExternalPhotoRequest(
    string Url,
    string? Caption = null
);

public record AdminUpdatePhotoRequest(
    string? Caption = null,
    int? SortOrder = null
);

public record AdminAddExternalVideoRequest(
    string Title,
    string VideoUrl,
    string? Caption = null,
    double? DurationSeconds = null
);

public record AdminUpdateVideoRequest(
    string? Title = null,
    string? Caption = null,
    double? DurationSeconds = null,
    int? SortOrder = null
);

public record AdminUserDto(
    Guid Id,
    string Email,
    string DisplayName,
    string Role,
    DateTime CreatedAtUtc,
    int SubmissionCount
);

public record UpdateCityRequest(
    string Name,
    string Slug,
    double Latitude,
    double Longitude
);
