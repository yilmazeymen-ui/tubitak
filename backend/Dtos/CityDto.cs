namespace backend.Dtos;

public record CityDto(
    int Id,
    string Name,
    string Slug,
    double Latitude,
    double Longitude,
    int ApprovedPlaceCount
);
