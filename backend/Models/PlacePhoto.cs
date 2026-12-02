namespace backend.Models;

public class PlacePhoto
{
    public int Id { get; set; }
    public string PlaceId { get; set; } = string.Empty;
    public string AssetPath { get; set; } = string.Empty;
    public string Caption { get; set; } = string.Empty;
    public int SortOrder { get; set; }

    public HistoricalPlace Place { get; set; } = null!;
}
