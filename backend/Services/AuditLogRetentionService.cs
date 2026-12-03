using backend.Data;
using Microsoft.EntityFrameworkCore;

namespace backend.Services;

public class AuditLogRetentionService(
    IServiceScopeFactory scopeFactory,
    IConfiguration configuration,
    ILogger<AuditLogRetentionService> logger) : BackgroundService
{
    private static readonly TimeSpan CleanupInterval = TimeSpan.FromHours(24);
    private static readonly TimeSpan InitialDelay = TimeSpan.FromMinutes(1);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        var retentionDays = configuration.GetValue<int?>("AuditLogging:RetentionDays") ?? 90;
        if (retentionDays <= 0)
        {
            logger.LogInformation("Audit log otomatik temizleme devre dışı (AuditLogging:RetentionDays={RetentionDays}).", retentionDays);
            return;
        }

        try
        {
            await Task.Delay(InitialDelay, stoppingToken);
        }
        catch (OperationCanceledException)
        {
            return;
        }

        while (!stoppingToken.IsCancellationRequested)
        {
            await CleanupExpiredLogsAsync(retentionDays, stoppingToken);

            try
            {
                await Task.Delay(CleanupInterval, stoppingToken);
            }
            catch (OperationCanceledException)
            {
                break;
            }
        }
    }

    private async Task CleanupExpiredLogsAsync(int retentionDays, CancellationToken cancellationToken)
    {
        try
        {
            var cutoffUtc = DateTime.UtcNow.AddDays(-retentionDays);
            await using var scope = scopeFactory.CreateAsyncScope();
            var dbContext = scope.ServiceProvider.GetRequiredService<AppDbContext>();

            var deletedCount = await dbContext.AuditLogs
                .Where(l => l.CreatedAtUtc < cutoffUtc)
                .ExecuteDeleteAsync(cancellationToken);

            if (deletedCount > 0)
            {
                logger.LogInformation(
                    "{DeletedCount} adet eski audit log kaydı temizlendi (saklama süresi: {RetentionDays} gün).",
                    deletedCount,
                    retentionDays);
            }

            var otpCutoffUtc = DateTime.UtcNow.AddHours(-24);
            var deletedOtpCount = await dbContext.EmailVerificationCodes
                .Where(c => c.ExpiresAtUtc < otpCutoffUtc || (c.IsUsed && c.CreatedAtUtc < otpCutoffUtc))
                .ExecuteDeleteAsync(cancellationToken);

            if (deletedOtpCount > 0)
            {
                logger.LogInformation(
                    "{DeletedOtpCount} adet süresi dolmuş/kullanılmış e-posta doğrulama kodu temizlendi.",
                    deletedOtpCount);
            }
        }
        catch (OperationCanceledException)
        {
            // Shutdown in progress
        }
        catch (Exception ex)
        {
            logger.LogError(ex, "Eski audit log kayıtları temizlenirken hata oluştu.");
        }
    }
}
