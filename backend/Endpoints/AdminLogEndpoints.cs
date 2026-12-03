using System.Globalization;
using System.Text;
using backend.Data;
using backend.Dtos;
using backend.Models;
using Microsoft.EntityFrameworkCore;

namespace backend.Endpoints;

public static class AdminLogEndpoints
{
    private const int DefaultPageSize = 25;
    private const int MaxPageSize = 100;
    private const int MaxExportRows = 5000;

    public static IEndpointRouteBuilder MapAdminLogEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/admin/logs")
            .WithTags("AdminLogs")
            .RequireAuthorization(policy => policy.RequireRole(UserRole.Admin.ToString()));

        group.MapGet("/", async (
            int? page,
            int? pageSize,
            string? category,
            string? level,
            string? action,
            Guid? actorUserId,
            string? targetType,
            string? targetId,
            string? search,
            DateTime? fromUtc,
            DateTime? toUtc,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var effectivePage = page is > 0 ? page.Value : 1;
            var effectivePageSize = pageSize is > 0
                ? Math.Min(pageSize.Value, MaxPageSize)
                : DefaultPageSize;

            var (query, filterError) = BuildFilteredQuery(
                dbContext,
                category,
                level,
                action,
                actorUserId,
                targetType,
                targetId,
                search,
                fromUtc,
                toUtc);

            if (filterError is not null)
            {
                return Results.BadRequest(new { message = filterError });
            }

            var totalCount = await query.CountAsync(cancellationToken);
            var totalPages = totalCount == 0
                ? 0
                : (int)Math.Ceiling(totalCount / (double)effectivePageSize);

            var items = await query
                .OrderByDescending(l => l.CreatedAtUtc)
                .ThenByDescending(l => l.Id)
                .Skip((effectivePage - 1) * effectivePageSize)
                .Take(effectivePageSize)
                .Select(l => new AuditLogListItemDto(
                    l.Id,
                    l.CreatedAtUtc,
                    l.Level.ToString(),
                    l.Category.ToString(),
                    l.Action,
                    l.ActorUserId,
                    l.ActorEmail,
                    l.ActorDisplayName,
                    l.ActorRole,
                    l.TargetType,
                    l.TargetId,
                    l.TargetDisplayName,
                    l.Summary,
                    l.IpAddress,
                    l.StatusCode
                ))
                .ToListAsync(cancellationToken);

            return Results.Ok(new PagedAuditLogsResponse(
                items,
                effectivePage,
                effectivePageSize,
                totalCount,
                totalPages));
        })
        .WithName("AdminGetLogs");

        group.MapGet("/summary", async (
            int? recentLimit,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var effectiveRecentLimit = recentLimit is > 0 ? Math.Min(recentLimit.Value, 25) : 10;
            var now = DateTime.UtcNow;
            var last24Hours = now.AddHours(-24);
            var last7Days = now.AddDays(-7);

            var baseQuery = dbContext.AuditLogs.AsNoTracking();

            var totalCount = await baseQuery.CountAsync(cancellationToken);
            var last24HoursCount = await baseQuery.CountAsync(l => l.CreatedAtUtc >= last24Hours, cancellationToken);
            var last7DaysCount = await baseQuery.CountAsync(l => l.CreatedAtUtc >= last7Days, cancellationToken);
            var failedLoginsLast24Hours = await baseQuery.CountAsync(
                l => l.CreatedAtUtc >= last24Hours && l.Action == "Auth.LoginFailed",
                cancellationToken);
            var errorsLast24Hours = await baseQuery.CountAsync(
                l => l.CreatedAtUtc >= last24Hours && l.Level == AuditLogLevel.Error,
                cancellationToken);

            var byCategoryRaw = await baseQuery
                .GroupBy(l => l.Category)
                .Select(g => new { Category = g.Key, Count = g.Count() })
                .ToListAsync(cancellationToken);

            var byLevelRaw = await baseQuery
                .GroupBy(l => l.Level)
                .Select(g => new { Level = g.Key, Count = g.Count() })
                .ToListAsync(cancellationToken);

            var byCategory = Enum.GetValues<AuditLogCategory>()
                .ToDictionary(
                    c => c.ToString(),
                    c => byCategoryRaw.FirstOrDefault(x => x.Category == c)?.Count ?? 0);

            var byLevel = Enum.GetValues<AuditLogLevel>()
                .ToDictionary(
                    lvl => lvl.ToString(),
                    lvl => byLevelRaw.FirstOrDefault(x => x.Level == lvl)?.Count ?? 0);

            var recentLogs = await baseQuery
                .OrderByDescending(l => l.CreatedAtUtc)
                .ThenByDescending(l => l.Id)
                .Take(effectiveRecentLimit)
                .Select(l => new AuditLogListItemDto(
                    l.Id,
                    l.CreatedAtUtc,
                    l.Level.ToString(),
                    l.Category.ToString(),
                    l.Action,
                    l.ActorUserId,
                    l.ActorEmail,
                    l.ActorDisplayName,
                    l.ActorRole,
                    l.TargetType,
                    l.TargetId,
                    l.TargetDisplayName,
                    l.Summary,
                    l.IpAddress,
                    l.StatusCode
                ))
                .ToListAsync(cancellationToken);

            return Results.Ok(new AuditLogSummaryDto(
                totalCount,
                last24HoursCount,
                last7DaysCount,
                failedLoginsLast24Hours,
                errorsLast24Hours,
                byCategory,
                byLevel,
                recentLogs));
        })
        .WithName("AdminGetLogsSummary");

        group.MapGet("/export", async (
            string? category,
            string? level,
            string? action,
            Guid? actorUserId,
            string? targetType,
            string? targetId,
            string? search,
            DateTime? fromUtc,
            DateTime? toUtc,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var (query, filterError) = BuildFilteredQuery(
                dbContext,
                category,
                level,
                action,
                actorUserId,
                targetType,
                targetId,
                search,
                fromUtc,
                toUtc);

            if (filterError is not null)
            {
                return Results.BadRequest(new { message = filterError });
            }

            var logs = await query
                .OrderByDescending(l => l.CreatedAtUtc)
                .ThenByDescending(l => l.Id)
                .Take(MaxExportRows)
                .ToListAsync(cancellationToken);

            var sb = new StringBuilder();
            sb.AppendLine("Id,CreatedAtUtc,Level,Category,Action,ActorEmail,ActorDisplayName,ActorRole,TargetType,TargetId,TargetDisplayName,Summary,IpAddress,HttpMethod,RequestPath,StatusCode,DetailsJson");

            foreach (var log in logs)
            {
                sb.Append(log.Id.ToString(CultureInfo.InvariantCulture)).Append(',');
                sb.Append(CsvEscape(log.CreatedAtUtc.ToString("O", CultureInfo.InvariantCulture))).Append(',');
                sb.Append(CsvEscape(log.Level.ToString())).Append(',');
                sb.Append(CsvEscape(log.Category.ToString())).Append(',');
                sb.Append(CsvEscape(log.Action)).Append(',');
                sb.Append(CsvEscape(log.ActorEmail)).Append(',');
                sb.Append(CsvEscape(log.ActorDisplayName)).Append(',');
                sb.Append(CsvEscape(log.ActorRole)).Append(',');
                sb.Append(CsvEscape(log.TargetType)).Append(',');
                sb.Append(CsvEscape(log.TargetId)).Append(',');
                sb.Append(CsvEscape(log.TargetDisplayName)).Append(',');
                sb.Append(CsvEscape(log.Summary)).Append(',');
                sb.Append(CsvEscape(log.IpAddress)).Append(',');
                sb.Append(CsvEscape(log.HttpMethod)).Append(',');
                sb.Append(CsvEscape(log.RequestPath)).Append(',');
                sb.Append(log.StatusCode?.ToString(CultureInfo.InvariantCulture) ?? string.Empty).Append(',');
                sb.AppendLine(CsvEscape(log.DetailsJson));
            }

            var utf8Bom = Encoding.UTF8.GetPreamble();
            var contentBytes = Encoding.UTF8.GetBytes(sb.ToString());
            var payload = new byte[utf8Bom.Length + contentBytes.Length];
            Buffer.BlockCopy(utf8Bom, 0, payload, 0, utf8Bom.Length);
            Buffer.BlockCopy(contentBytes, 0, payload, utf8Bom.Length, contentBytes.Length);

            var fileName = $"audit-logs-{DateTime.UtcNow:yyyyMMdd-HHmmss}.csv";
            return Results.File(payload, "text/csv; charset=utf-8", fileName);
        })
        .WithName("AdminExportLogs");

        group.MapGet("/{id:long}", async (
            long id,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var log = await dbContext.AuditLogs
                .AsNoTracking()
                .FirstOrDefaultAsync(l => l.Id == id, cancellationToken);

            return log is null
                ? Results.NotFound(new { message = $"'{id}' numaralı log kaydı bulunamadı." })
                : Results.Ok(AuditLogDetailDto.FromEntity(log));
        })
        .WithName("AdminGetLogById");

        return app;
    }

    private static (IQueryable<AuditLog> Query, string? Error) BuildFilteredQuery(
        AppDbContext dbContext,
        string? category,
        string? level,
        string? action,
        Guid? actorUserId,
        string? targetType,
        string? targetId,
        string? search,
        DateTime? fromUtc,
        DateTime? toUtc)
    {
        var query = dbContext.AuditLogs.AsNoTracking().AsQueryable();

        if (!string.IsNullOrWhiteSpace(category))
        {
            if (!Enum.TryParse<AuditLogCategory>(category.Trim(), ignoreCase: true, out var parsedCategory))
            {
                return (query, "Geçersiz kategori filtresi. Auth, Place, Photo, User, City veya System kullanın.");
            }

            query = query.Where(l => l.Category == parsedCategory);
        }

        if (!string.IsNullOrWhiteSpace(level))
        {
            if (!Enum.TryParse<AuditLogLevel>(level.Trim(), ignoreCase: true, out var parsedLevel))
            {
                return (query, "Geçersiz seviye filtresi. Info, Warning veya Error kullanın.");
            }

            query = query.Where(l => l.Level == parsedLevel);
        }

        if (!string.IsNullOrWhiteSpace(action))
        {
            var normalizedAction = action.Trim().ToLowerInvariant();
            query = query.Where(l => l.Action.ToLower().Contains(normalizedAction));
        }

        if (actorUserId.HasValue)
        {
            query = query.Where(l => l.ActorUserId == actorUserId.Value);
        }

        if (!string.IsNullOrWhiteSpace(targetType))
        {
            var normalizedTargetType = targetType.Trim().ToLowerInvariant();
            query = query.Where(l => l.TargetType != null && l.TargetType.ToLower() == normalizedTargetType);
        }

        if (!string.IsNullOrWhiteSpace(targetId))
        {
            var normalizedTargetId = targetId.Trim();
            query = query.Where(l => l.TargetId == normalizedTargetId);
        }

        if (fromUtc.HasValue)
        {
            var from = DateTime.SpecifyKind(fromUtc.Value, DateTimeKind.Utc);
            query = query.Where(l => l.CreatedAtUtc >= from);
        }

        if (toUtc.HasValue)
        {
            var to = DateTime.SpecifyKind(toUtc.Value, DateTimeKind.Utc);
            query = query.Where(l => l.CreatedAtUtc <= to);
        }

        if (!string.IsNullOrWhiteSpace(search))
        {
            var term = search.Trim().ToLowerInvariant();
            query = query.Where(l =>
                l.Summary.ToLower().Contains(term) ||
                l.Action.ToLower().Contains(term) ||
                (l.ActorEmail != null && l.ActorEmail.ToLower().Contains(term)) ||
                (l.ActorDisplayName != null && l.ActorDisplayName.ToLower().Contains(term)) ||
                (l.TargetDisplayName != null && l.TargetDisplayName.ToLower().Contains(term)) ||
                (l.TargetId != null && l.TargetId.ToLower().Contains(term)) ||
                (l.IpAddress != null && l.IpAddress.ToLower().Contains(term)));
        }

        return (query, null);
    }

    private static string CsvEscape(string? value)
    {
        if (string.IsNullOrEmpty(value))
        {
            return string.Empty;
        }

        var safe = value;
        if (safe[0] is '=' or '+' or '-' or '@' or '\t' or '\r')
        {
            safe = "'" + safe;
        }

        if (safe.Contains('"') || safe.Contains(',') || safe.Contains('\n') || safe.Contains('\r'))
        {
            return $"\"{safe.Replace("\"", "\"\"")}\"";
        }

        return safe;
    }
}
