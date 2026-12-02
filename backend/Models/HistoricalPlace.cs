namespace backend.Models;

public class HistoricalPlace
{
    public string Id { get; set; } = string.Empty;
    public int StopNumber { get; set; }
    public string Name { get; set; } = string.Empty;
    public string Subtitle { get; set; } = string.Empty;
    public string Category { get; set; } = string.Empty;
    public string Era { get; set; } = string.Empty;
    public string YearLabel { get; set; } = string.Empty;
    public double Latitude { get; set; }
    public double Longitude { get; set; }
    public string SymbolType { get; set; } = string.Empty;
    public string ImageFolder { get; set; } = string.Empty;
    public string Summary { get; set; } = string.Empty;
    public string History { get; set; } = string.Empty;
    public string CulturalNote { get; set; } = string.Empty;
    public string Address { get; set; } = string.Empty;

    public ICollection<PlacePhoto> Photos { get; set; } = [];
    public ICollection<PlaceSource> Sources { get; set; } = [];
}
