using System.Security.Claims;
using System.Text.Encodings.Web;
using System.Text.Json;
using backend.Data;
using backend.Models;

namespace backend.Services;

public sealed record AuditLogEntry(
    AuditLogCategory Category,
    string Action,
    string Summary,
    AuditLogLevel Level = AuditLogLevel.Info,
    string? TargetType = null,
    string? TargetId = null,
    string? TargetDisplayName = null,
    object? Details = null,
    int? StatusCode = null,
    Guid? ActorUserIdOverride = null,
    string? ActorEmailOverride = null,
    string? ActorDisplayNameOverride = null,
    string? ActorRoleOverride = null,
    bool SuppressActorUserId = false
);

public class AuditLogService(
    AppDbContext dbContext,
    IServiceScopeFactory scopeFactory,
    IHttpContextAccessor httpContextAccessor,
    ILogger<AuditLogService> logger)
{
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
        WriteIndented = false
    };

    /// <summary>
    /// Adds an audit log record to the current scoped AppDbContext so it is committed
    /// atomically with the endpoint's SaveChangesAsync call.
    /// </summary>
    public void Stage(AuditLogEntry entry)
    {
        dbContext.AuditLogs.Add(BuildEntity(entry));
    }

    /// <summary>
    /// Writes an audit log record using an isolated DbContext scope.
    /// Useful for failed logins or unhandled exceptions where the request DbContext
    /// should not be committed or may contain invalid state.
    /// </summary>
    public async Task WriteAsync(AuditLogEntry entry, CancellationToken cancellationToken = default)
    {
        try
        {
            var entity = BuildEntity(entry);
            await using var scope = scopeFactory.CreateAsyncScope();
            var isolatedDb = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            isolatedDb.AuditLogs.Add(entity);
            await isolatedDb.SaveChangesAsync(cancellationToken);
        }
        catch (Exception ex)
        {
            logger.LogError(ex, "Audit log kaydı yazılırken hata oluştu. Action: {Action}", entry.Action);
        }
    }

    private AuditLog BuildEntity(AuditLogEntry entry)
    {
        var httpContext = httpContextAccessor.HttpContext;
        var principal = httpContext?.User;

        Guid? actorUserId = entry.SuppressActorUserId ? null : entry.ActorUserIdOverride;
        if (!entry.SuppressActorUserId &&
            !actorUserId.HasValue &&
            Guid.TryParse(principal?.FindFirstValue(ClaimTypes.NameIdentifier), out var parsedUserId))
        {
            actorUserId = parsedUserId;
        }

        var actorEmail = entry.ActorEmailOverride ?? principal?.FindFirstValue(ClaimTypes.Email);
        var actorDisplayName = entry.ActorDisplayNameOverride ?? principal?.FindFirstValue(ClaimTypes.Name);
        var actorRole = entry.ActorRoleOverride ?? principal?.FindFirstValue(ClaimTypes.Role);

        if (string.IsNullOrWhiteSpace(actorRole))
        {
            actorRole = actorUserId.HasValue ? null : "Anonymous";
        }

        var ipAddress = httpContext?.Connection.RemoteIpAddress?.ToString();
        var userAgent = httpContext?.Request.Headers.UserAgent.ToString();
        var httpMethod = httpContext?.Request.Method;
        var requestPath = httpContext?.Request.Path.Value;

        string? detailsJson = null;
        if (entry.Details is not null)
        {
            detailsJson = entry.Details is string raw
                ? raw
                : JsonSerializer.Serialize(entry.Details, JsonOptions);
        }

        return new AuditLog
        {
            CreatedAtUtc = DateTime.UtcNow,
            Level = entry.Level,
            Category = entry.Category,
            Action = Truncate(entry.Action, 80) ?? string.Empty,
            ActorUserId = actorUserId,
            ActorEmail = Truncate(actorEmail, 256),
            ActorDisplayName = Truncate(actorDisplayName, 100),
            ActorRole = Truncate(actorRole, 32),
            TargetType = Truncate(entry.TargetType, 50),
            TargetId = Truncate(entry.TargetId, 100),
            TargetDisplayName = Truncate(entry.TargetDisplayName, 200),
            Summary = Truncate(entry.Summary, 500) ?? string.Empty,
            DetailsJson = detailsJson,
            IpAddress = Truncate(ipAddress, 64),
            UserAgent = Truncate(userAgent, 300),
            HttpMethod = Truncate(httpMethod, 10),
            RequestPath = Truncate(requestPath, 255),
            StatusCode = entry.StatusCode
        };
    }

    private static string? Truncate(string? value, int maxLength)
    {
        if (string.IsNullOrWhiteSpace(value))
        {
            return null;
        }

        var trimmed = value.Trim();
        return trimmed.Length <= maxLength ? trimmed : trimmed[..maxLength];
    }
}
