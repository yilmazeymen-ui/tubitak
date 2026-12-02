using backend.Models;

namespace backend.Dtos;

public record PlacePhotoDto(
    string AssetPath,
    string Caption
);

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
    IReadOnlyList<string> Sources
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
                .ToList()
        );
}
