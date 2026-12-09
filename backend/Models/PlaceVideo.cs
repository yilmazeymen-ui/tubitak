namespace backend.Models;

public class PlaceVideo
{
    public int Id { get; set; }
    public string PlaceId { get; set; } = string.Empty;
    public string Title { get; set; } = string.Empty;
    public string VideoUrl { get; set; } = string.Empty;
    public string Caption { get; set; } = string.Empty;
    public double? DurationSeconds { get; set; }
    public long? FileSizeBytes { get; set; }
    public string? ContentType { get; set; }
    public int SortOrder { get; set; }
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;
    public DateTime? UpdatedAtUtc { get; set; }

    public HistoricalPlace Place { get; set; } = null!;
}
