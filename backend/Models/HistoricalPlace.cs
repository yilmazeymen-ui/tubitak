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

    public bool ArEnabled { get; set; } = true;
    public int ArTriggerRadiusMeters { get; set; } = 150;
    public double ArHeightMeters { get; set; } = 2.0;
    public string? ArShortGuide { get; set; }
    public int? ArAudioTrackId { get; set; }
    public ArAudioTrack? ArAudioTrack { get; set; }
    public bool ArAudioAutoPlay { get; set; } = true;

    public int CityId { get; set; }
    public City City { get; set; } = null!;

    public ModerationStatus Status { get; set; } = ModerationStatus.Pending;
    public bool IsAnonymous { get; set; }
    public Guid? SubmittedByUserId { get; set; }
    public User? SubmittedByUser { get; set; }
    public string? SubmittedByDisplayName { get; set; }
    public string? SubmittedByEmail { get; set; }
    public Guid? ReviewedByUserId { get; set; }
    public User? ReviewedByUser { get; set; }
    public string? ReviewedByDisplayName { get; set; }
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;
    public DateTime? UpdatedAtUtc { get; set; }
    public DateTime? ReviewedAtUtc { get; set; }
    public string? RejectionReason { get; set; }

    public ICollection<PlacePhoto> Photos { get; set; } = [];
    public ICollection<PlaceVideo> Videos { get; set; } = [];
    public ICollection<PlaceSource> Sources { get; set; } = [];
    public ICollection<ArFocusCue> ArFocusCues { get; set; } = [];
}
