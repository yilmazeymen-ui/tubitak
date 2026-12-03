namespace backend.Models;

public class AuditLog
{
    public long Id { get; set; }
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;
    public AuditLogLevel Level { get; set; } = AuditLogLevel.Info;
    public AuditLogCategory Category { get; set; }
    public string Action { get; set; } = string.Empty;

    public Guid? ActorUserId { get; set; }
    public User? ActorUser { get; set; }
    public string? ActorEmail { get; set; }
    public string? ActorDisplayName { get; set; }
    public string? ActorRole { get; set; }

    public string? TargetType { get; set; }
    public string? TargetId { get; set; }
    public string? TargetDisplayName { get; set; }

    public string Summary { get; set; } = string.Empty;
    public string? DetailsJson { get; set; }

    public string? IpAddress { get; set; }
    public string? UserAgent { get; set; }
    public string? HttpMethod { get; set; }
    public string? RequestPath { get; set; }
    public int? StatusCode { get; set; }
}
