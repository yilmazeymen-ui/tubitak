namespace backend.Models;

public class ArFocusCue
{
    public int Id { get; set; }
    public string PlaceId { get; set; } = string.Empty;
    public HistoricalPlace Place { get; set; } = null!;

    public double StartSeconds { get; set; }
    public double? EndSeconds { get; set; }

    public string Title { get; set; } = string.Empty;
    public string? InstructionText { get; set; }

    /// <summary>
    /// "customPoint" (haritadan özel GPS + yükseklik) veya "place" (kayıtlı başka bir mekan).
    /// </summary>
    public string TargetType { get; set; } = "customPoint";

    public string? TargetPlaceId { get; set; }
    public HistoricalPlace? TargetPlace { get; set; }

    public double? Latitude { get; set; }
    public double? Longitude { get; set; }
    public double HeightMeters { get; set; } = 2.0;
    public string? AccentColorHex { get; set; }
    public int SortOrder { get; set; }
}
