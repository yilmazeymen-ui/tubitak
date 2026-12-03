using System.Text.Json;
using backend.Models;

namespace backend.Dtos;

public record AuditLogListItemDto(
    long Id,
    DateTime CreatedAtUtc,
    string Level,
    string Category,
    string Action,
    Guid? ActorUserId,
    string? ActorEmail,
    string? ActorDisplayName,
    string? ActorRole,
    string? TargetType,
    string? TargetId,
    string? TargetDisplayName,
    string Summary,
    string? IpAddress,
    int? StatusCode
)
{
    public static AuditLogListItemDto FromEntity(AuditLog log) => new(
        log.Id,
        log.CreatedAtUtc,
        log.Level.ToString(),
        log.Category.ToString(),
        log.Action,
        log.ActorUserId,
        log.ActorEmail,
        log.ActorDisplayName,
        log.ActorRole,
        log.TargetType,
        log.TargetId,
        log.TargetDisplayName,
        log.Summary,
        log.IpAddress,
        log.StatusCode
    );
}

public record AuditLogDetailDto(
    long Id,
    DateTime CreatedAtUtc,
    string Level,
    string Category,
    string Action,
    Guid? ActorUserId,
    string? ActorEmail,
    string? ActorDisplayName,
    string? ActorRole,
    string? TargetType,
    string? TargetId,
    string? TargetDisplayName,
    string Summary,
    JsonElement? Details,
    string? DetailsJson,
    string? IpAddress,
    string? UserAgent,
    string? HttpMethod,
    string? RequestPath,
    int? StatusCode
)
{
    public static AuditLogDetailDto FromEntity(AuditLog log)
    {
        JsonElement? parsedDetails = null;
        if (!string.IsNullOrWhiteSpace(log.DetailsJson))
        {
            try
            {
                using var doc = JsonDocument.Parse(log.DetailsJson);
                parsedDetails = doc.RootElement.Clone();
            }
            catch (JsonException)
            {
                parsedDetails = null;
            }
        }

        return new AuditLogDetailDto(
            log.Id,
            log.CreatedAtUtc,
            log.Level.ToString(),
            log.Category.ToString(),
            log.Action,
            log.ActorUserId,
            log.ActorEmail,
            log.ActorDisplayName,
            log.ActorRole,
            log.TargetType,
            log.TargetId,
            log.TargetDisplayName,
            log.Summary,
            parsedDetails,
            log.DetailsJson,
            log.IpAddress,
            log.UserAgent,
            log.HttpMethod,
            log.RequestPath,
            log.StatusCode
        );
    }
}

public record PagedAuditLogsResponse(
    IReadOnlyList<AuditLogListItemDto> Items,
    int Page,
    int PageSize,
    int TotalCount,
    int TotalPages
);

public record AuditLogSummaryDto(
    int TotalCount,
    int Last24HoursCount,
    int Last7DaysCount,
    int FailedLoginsLast24Hours,
    int ErrorsLast24Hours,
    IReadOnlyDictionary<string, int> ByCategory,
    IReadOnlyDictionary<string, int> ByLevel,
    IReadOnlyList<AuditLogListItemDto> RecentLogs
);
