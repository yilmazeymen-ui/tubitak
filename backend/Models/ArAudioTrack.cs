namespace backend.Models;

public class ArAudioTrack
{
    public int Id { get; set; }
    public string Title { get; set; } = string.Empty;
    public string? Description { get; set; }
    public string AudioUrl { get; set; } = string.Empty;
    public double? DurationSeconds { get; set; }
    public long? FileSizeBytes { get; set; }
    public string? ContentType { get; set; }
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;
    public DateTime? UpdatedAtUtc { get; set; }

    public ICollection<HistoricalPlace> Places { get; set; } = [];
}
