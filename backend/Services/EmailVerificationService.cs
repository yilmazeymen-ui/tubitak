using System.Security.Cryptography;
using System.Text;
using backend.Data;
using backend.Models;
using Microsoft.EntityFrameworkCore;

namespace backend.Services;

public sealed record SendVerificationCodeResult(
    bool Succeeded,
    bool IsCooldownActive = false,
    int RemainingCooldownSeconds = 0,
    int ExpiresInSeconds = 0,
    int ResendAfterSeconds = 0,
    string? ErrorMessage = null);

public sealed record VerifyCodeResult(
    bool Succeeded,
    string? ErrorMessage = null,
    string? FailureReason = null);

public sealed class EmailVerificationService(
    AppDbContext dbContext,
    IEmailSender emailSender,
    ILogger<EmailVerificationService> logger)
{
    public static readonly TimeSpan CodeExpiration = TimeSpan.FromMinutes(10);
    public static readonly TimeSpan ResendCooldown = TimeSpan.FromSeconds(60);
    public const int MaxVerificationAttempts = 5;

    public async Task<SendVerificationCodeResult> SendRegistrationCodeAsync(
        string normalizedEmail,
        CancellationToken cancellationToken = default)
    {
        var now = DateTime.UtcNow;

        var latestCode = await dbContext.EmailVerificationCodes
            .AsNoTracking()
            .Where(c => c.Email == normalizedEmail)
            .OrderByDescending(c => c.LastSentAtUtc)
            .FirstOrDefaultAsync(cancellationToken);

        if (latestCode is not null)
        {
            var nextAllowedAt = latestCode.LastSentAtUtc.Add(ResendCooldown);
            if (nextAllowedAt > now)
            {
                var remainingSeconds = Math.Max(1, (int)Math.Ceiling((nextAllowedAt - now).TotalSeconds));
                return new SendVerificationCodeResult(
                    Succeeded: false,
                    IsCooldownActive: true,
                    RemainingCooldownSeconds: remainingSeconds,
                    ErrorMessage: $"Yeni doğrulama kodu istemek için lütfen {remainingSeconds} saniye bekleyin.");
            }
        }

        var code = RandomNumberGenerator.GetInt32(100_000, 1_000_000).ToString("D6");

        try
        {
            await emailSender.SendVerificationCodeAsync(
                normalizedEmail,
                code,
                CodeExpiration,
                cancellationToken);
        }
        catch (Exception ex)
        {
            logger.LogError(ex, "Doğrulama e-postası gönderilirken hata oluştu: {Email}", normalizedEmail);
            return new SendVerificationCodeResult(
                Succeeded: false,
                ErrorMessage: "Doğrulama e-postası gönderilemedi. Lütfen daha sonra tekrar deneyin.");
        }

        var existingActiveCodes = await dbContext.EmailVerificationCodes
            .Where(c => c.Email == normalizedEmail && !c.IsUsed)
            .ToListAsync(cancellationToken);

        foreach (var existing in existingActiveCodes)
        {
            existing.IsUsed = true;
        }

        var verificationRecord = new EmailVerificationCode
        {
            Id = Guid.NewGuid(),
            Email = normalizedEmail,
            CodeHash = HashCodeWithSalt(normalizedEmail, code),
            ExpiresAtUtc = now.Add(CodeExpiration),
            LastSentAtUtc = now,
            AttemptCount = 0,
            IsUsed = false,
            CreatedAtUtc = now
        };

        dbContext.EmailVerificationCodes.Add(verificationRecord);
        await dbContext.SaveChangesAsync(cancellationToken);

        return new SendVerificationCodeResult(
            Succeeded: true,
            ExpiresInSeconds: (int)CodeExpiration.TotalSeconds,
            ResendAfterSeconds: (int)ResendCooldown.TotalSeconds);
    }

    public async Task<SendVerificationCodeResult> SendAccountExistsNoticeWithCooldownAsync(
        string normalizedEmail,
        CancellationToken cancellationToken = default)
    {
        var now = DateTime.UtcNow;

        var latestCode = await dbContext.EmailVerificationCodes
            .AsNoTracking()
            .Where(c => c.Email == normalizedEmail)
            .OrderByDescending(c => c.LastSentAtUtc)
            .FirstOrDefaultAsync(cancellationToken);

        if (latestCode is not null)
        {
            var nextAllowedAt = latestCode.LastSentAtUtc.Add(ResendCooldown);
            if (nextAllowedAt > now)
            {
                var remainingSeconds = Math.Max(1, (int)Math.Ceiling((nextAllowedAt - now).TotalSeconds));
                return new SendVerificationCodeResult(
                    Succeeded: false,
                    IsCooldownActive: true,
                    RemainingCooldownSeconds: remainingSeconds,
                    ErrorMessage: $"Yeni doğrulama kodu istemek için lütfen {remainingSeconds} saniye bekleyin.");
            }
        }

        try
        {
            await emailSender.SendAccountExistsNoticeAsync(normalizedEmail, cancellationToken);
        }
        catch (Exception ex)
        {
            logger.LogError(ex, "Mevcut hesap bilgilendirme e-postası gönderilirken hata oluştu: {Email}", normalizedEmail);
            return new SendVerificationCodeResult(
                Succeeded: false,
                ErrorMessage: "Doğrulama e-postası gönderilemedi. Lütfen daha sonra tekrar deneyin.");
        }

        var noticeRecord = new EmailVerificationCode
        {
            Id = Guid.NewGuid(),
            Email = normalizedEmail,
            CodeHash = "ACCOUNT_EXISTS_NOTICE",
            ExpiresAtUtc = now,
            LastSentAtUtc = now,
            AttemptCount = MaxVerificationAttempts,
            IsUsed = true,
            CreatedAtUtc = now
        };

        dbContext.EmailVerificationCodes.Add(noticeRecord);
        await dbContext.SaveChangesAsync(cancellationToken);

        return new SendVerificationCodeResult(
            Succeeded: true,
            ExpiresInSeconds: (int)CodeExpiration.TotalSeconds,
            ResendAfterSeconds: (int)ResendCooldown.TotalSeconds);
    }

    public async Task<VerifyCodeResult> VerifyAndConsumeCodeAsync(
        string normalizedEmail,
        string rawCode,
        CancellationToken cancellationToken = default)
    {
        var code = rawCode.Trim();
        if (code.Length != 6 || !code.All(char.IsAsciiDigit))
        {
            return new VerifyCodeResult(
                Succeeded: false,
                ErrorMessage: "Doğrulama kodu 6 haneli bir sayı olmalıdır.",
                FailureReason: "InvalidFormat");
        }

        var now = DateTime.UtcNow;

        var record = await dbContext.EmailVerificationCodes
            .AsNoTracking()
            .Where(c => c.Email == normalizedEmail && !c.IsUsed)
            .OrderByDescending(c => c.CreatedAtUtc)
            .FirstOrDefaultAsync(cancellationToken);

        if (record is null || record.ExpiresAtUtc <= now)
        {
            return new VerifyCodeResult(
                Succeeded: false,
                ErrorMessage: "Doğrulama kodu geçersiz veya süresi dolmuş. Lütfen yeni bir kod isteyin.",
                FailureReason: record is null ? "NotFound" : "Expired");
        }

        if (record.AttemptCount >= MaxVerificationAttempts)
        {
            await dbContext.EmailVerificationCodes
                .Where(c => c.Id == record.Id && !c.IsUsed)
                .ExecuteUpdateAsync(s => s.SetProperty(c => c.IsUsed, true), cancellationToken);

            return new VerifyCodeResult(
                Succeeded: false,
                ErrorMessage: "Çok fazla hatalı doğrulama denemesi yapıldı. Lütfen yeni bir kod isteyin.",
                FailureReason: "TooManyAttempts");
        }

        if (!VerifyCodeHash(normalizedEmail, code, record.CodeHash))
        {
            var nextAttempt = record.AttemptCount + 1;
            var exhausted = nextAttempt >= MaxVerificationAttempts;

            var affected = await dbContext.EmailVerificationCodes
                .Where(c => c.Id == record.Id && !c.IsUsed && c.AttemptCount == record.AttemptCount)
                .ExecuteUpdateAsync(
                    s => s
                        .SetProperty(c => c.AttemptCount, nextAttempt)
                        .SetProperty(c => c.IsUsed, exhausted),
                    cancellationToken);

            if (affected == 0)
            {
                var updated = await dbContext.EmailVerificationCodes
                    .AsNoTracking()
                    .Where(c => c.Id == record.Id)
                    .Select(c => new { c.IsUsed, c.AttemptCount })
                    .FirstOrDefaultAsync(cancellationToken);

                exhausted = updated is null || updated.IsUsed || updated.AttemptCount >= MaxVerificationAttempts;
            }

            return new VerifyCodeResult(
                Succeeded: false,
                ErrorMessage: exhausted
                    ? "Çok fazla hatalı doğrulama denemesi yapıldı. Lütfen yeni bir kod isteyin."
                    : "Doğrulama kodu hatalı.",
                FailureReason: exhausted ? "TooManyAttempts" : "Mismatch");
        }

        var consumed = await dbContext.EmailVerificationCodes
            .Where(c => c.Id == record.Id && !c.IsUsed && c.ExpiresAtUtc > now && c.AttemptCount < MaxVerificationAttempts)
            .ExecuteUpdateAsync(s => s.SetProperty(c => c.IsUsed, true), cancellationToken);

        if (consumed == 0)
        {
            return new VerifyCodeResult(
                Succeeded: false,
                ErrorMessage: "Doğrulama kodu geçersiz veya süresi dolmuş. Lütfen yeni bir kod isteyin.",
                FailureReason: "AlreadyUsed");
        }

        return new VerifyCodeResult(Succeeded: true);
    }

    private static string HashCodeWithSalt(string normalizedEmail, string code)
    {
        var salt = RandomNumberGenerator.GetBytes(16);
        var hash = ComputeHash(salt, normalizedEmail, code);
        return $"{Convert.ToBase64String(salt)}.{Convert.ToBase64String(hash)}";
    }

    private static bool VerifyCodeHash(string normalizedEmail, string code, string storedValue)
    {
        var parts = storedValue.Split('.', 2);
        if (parts.Length != 2)
        {
            return false;
        }

        try
        {
            var salt = Convert.FromBase64String(parts[0]);
            var expectedHash = Convert.FromBase64String(parts[1]);
            var actualHash = ComputeHash(salt, normalizedEmail, code);
            return CryptographicOperations.FixedTimeEquals(actualHash, expectedHash);
        }
        catch (FormatException)
        {
            return false;
        }
    }

    private static byte[] ComputeHash(byte[] salt, string normalizedEmail, string code)
    {
        var payload = Encoding.UTF8.GetBytes($"{normalizedEmail}:{code}");
        var combined = new byte[salt.Length + payload.Length];
        Buffer.BlockCopy(salt, 0, combined, 0, salt.Length);
        Buffer.BlockCopy(payload, 0, combined, salt.Length, payload.Length);
        return SHA256.HashData(combined);
    }
}
