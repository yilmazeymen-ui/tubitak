namespace backend.Models;

public class PlaceSource
{
    public int Id { get; set; }
    public string PlaceId { get; set; } = string.Empty;
    public string Name { get; set; } = string.Empty;
    public int SortOrder { get; set; }

    public HistoricalPlace Place { get; set; } = null!;
}
