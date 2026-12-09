using System.Net.Mail;
using System.Security.Claims;
using backend.Data;
using backend.Dtos;
using backend.Models;
using backend.Services;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace backend.Endpoints;

public static class AuthEndpoints
{
    private const int MaxFailedLoginAttemptsGlobal = 50;
    private static readonly TimeSpan LockoutDuration = TimeSpan.FromMinutes(15);
    private static readonly User DummyUser = new();
    private static readonly string DummyPasswordHash = new PasswordHasher<User>().HashPassword(DummyUser, "DummyPassword!2026");

    public static IEndpointRouteBuilder MapAuthEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/auth").WithTags("Auth");

        group.MapPost("/register/send-code", async (
            SendRegisterCodeRequest request,
            AppDbContext dbContext,
            EmailVerificationService emailVerificationService,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var email = request.Email?.Trim().ToLowerInvariant() ?? string.Empty;

            if (!IsValidEmail(email))
            {
                return Results.BadRequest(new { message = "Geçerli bir e-posta adresi giriniz." });
            }

            var exists = await dbContext.Users.AnyAsync(u => u.Email == email, cancellationToken);
            var sendResult = exists
                ? await emailVerificationService.SendAccountExistsNoticeWithCooldownAsync(email, cancellationToken)
                : await emailVerificationService.SendRegistrationCodeAsync(email, cancellationToken);

            if (!sendResult.Succeeded)
            {
                if (sendResult.IsCooldownActive)
                {
                    return Results.Json(
                        new
                        {
                            message = sendResult.ErrorMessage,
                            retryAfterSeconds = sendResult.RemainingCooldownSeconds
                        },
                        statusCode: StatusCodes.Status429TooManyRequests);
                }

                return Results.Json(
                    new { message = sendResult.ErrorMessage ?? "Doğrulama kodu gönderilemedi." },
                    statusCode: StatusCodes.Status503ServiceUnavailable);
            }

            await auditLogService.WriteAsync(new AuditLogEntry(
                Category: AuditLogCategory.Auth,
                Action: exists ? "Auth.VerificationCodeSuppressed" : "Auth.VerificationCodeSent",
                Summary: exists
                    ? $"Kayıtlı e-posta için doğrulama kodu yerine bilgilendirme gönderildi: {email}."
                    : $"Kayıt doğrulama kodu gönderildi: {email}.",
                Level: AuditLogLevel.Info,
                TargetType: "EmailVerification",
                TargetId: null,
                TargetDisplayName: email,
                Details: new { email, existingAccount = exists, expiresInSeconds = sendResult.ExpiresInSeconds },
                StatusCode: StatusCodes.Status200OK,
                ActorEmailOverride: email,
                ActorRoleOverride: "Anonymous"),
                cancellationToken);

            return Results.Ok(new SendRegisterCodeResponse(
                Message: "Doğrulama kodu e-posta adresinize gönderildi.",
                ExpiresInSeconds: sendResult.ExpiresInSeconds,
                ResendAfterSeconds: sendResult.ResendAfterSeconds));
        })
        .RequireRateLimiting("auth-otp")
        .WithName("SendRegisterVerificationCode");

        group.MapPost("/register", async (
            RegisterRequest request,
            AppDbContext dbContext,
            IPasswordHasher<User> passwordHasher,
            JwtTokenService jwtTokenService,
            EmailVerificationService emailVerificationService,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var email = request.Email?.Trim().ToLowerInvariant() ?? string.Empty;
            var displayName = request.DisplayName?.Trim() ?? string.Empty;
            var password = request.Password ?? string.Empty;
            var code = request.Code?.Trim() ?? string.Empty;

            if (!IsValidEmail(email))
            {
                return Results.BadRequest(new { message = "Geçerli bir e-posta adresi giriniz." });
            }

            if (string.IsNullOrWhiteSpace(displayName) || displayName.Length < 2 || displayName.Length > 100)
            {
                return Results.BadRequest(new { message = "Görünen ad 2 ile 100 karakter arasında olmalıdır." });
            }

            var passwordError = PasswordPolicy.Validate(password);
            if (passwordError is not null)
            {
                return Results.BadRequest(new { message = passwordError });
            }

            if (string.IsNullOrWhiteSpace(code))
            {
                return Results.BadRequest(new { message = "E-posta doğrulama kodu zorunludur." });
            }

            var verifyResult = await emailVerificationService.VerifyAndConsumeCodeAsync(email, code, cancellationToken);
            if (!verifyResult.Succeeded)
            {
                await auditLogService.WriteAsync(new AuditLogEntry(
                    Category: AuditLogCategory.Auth,
                    Action: "Auth.VerificationCodeFailed",
                    Summary: $"Başarısız kayıt doğrulama kodu denemesi: {email}.",
                    Level: AuditLogLevel.Warning,
                    TargetType: "EmailVerification",
                    TargetId: null,
                    TargetDisplayName: email,
                    Details: new { email, reason = verifyResult.FailureReason },
                    StatusCode: StatusCodes.Status400BadRequest,
                    ActorEmailOverride: email,
                    ActorRoleOverride: "Anonymous"),
                    cancellationToken);

                return Results.BadRequest(new { message = verifyResult.ErrorMessage ?? "Doğrulama kodu geçersiz." });
            }

            var exists = await dbContext.Users.AnyAsync(u => u.Email == email, cancellationToken);
            if (exists)
            {
                return Results.Conflict(new { message = "Bu e-posta adresi zaten kayıtlı." });
            }

            var user = new User
            {
                Id = Guid.NewGuid(),
                Email = email,
                DisplayName = displayName,
                Role = UserRole.User,
                CreatedAtUtc = DateTime.UtcNow
            };
            user.PasswordHash = passwordHasher.HashPassword(user, password);

            dbContext.Users.Add(user);
            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Auth,
                Action: "Auth.Register",
                Summary: $"Yeni kullanıcı kaydoldu: {user.DisplayName} ({user.Email}).",
                Level: AuditLogLevel.Info,
                TargetType: "User",
                TargetId: user.Id.ToString(),
                TargetDisplayName: user.Email,
                Details: new { email = user.Email, displayName = user.DisplayName, emailVerified = true },
                StatusCode: StatusCodes.Status201Created,
                ActorUserIdOverride: user.Id,
                ActorEmailOverride: user.Email,
                ActorDisplayNameOverride: user.DisplayName,
                ActorRoleOverride: user.Role.ToString()));

            await dbContext.SaveChangesAsync(cancellationToken);

            var (token, expiresAtUtc) = jwtTokenService.CreateToken(user);
            return Results.Created("/api/auth/me", new AuthResponse(token, expiresAtUtc, UserProfileDto.FromEntity(user)));
        })
        .RequireRateLimiting("auth-register")
        .WithName("RegisterUser");

        group.MapPost("/login", async (
            LoginRequest request,
            HttpContext httpContext,
            AppDbContext dbContext,
            IPasswordHasher<User> passwordHasher,
            JwtTokenService jwtTokenService,
            LoginThrottleService loginThrottle,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var email = request.Email?.Trim().ToLowerInvariant() ?? string.Empty;
            var password = request.Password ?? string.Empty;

            if (string.IsNullOrWhiteSpace(email) || string.IsNullOrWhiteSpace(password))
            {
                return Results.BadRequest(new { message = "E-posta ve parola zorunludur." });
            }

            var clientIp = httpContext.Connection.RemoteIpAddress?.ToString() ?? "unknown";

            if (loginThrottle.IsBlocked(email, clientIp, out _))
            {
                await auditLogService.WriteAsync(new AuditLogEntry(
                    Category: AuditLogCategory.Auth,
                    Action: "Auth.LoginBlocked",
                    Summary: $"IP bazlı geçici kilit nedeniyle giriş engellendi: {email}.",
                    Level: AuditLogLevel.Warning,
                    TargetType: "User",
                    TargetId: null,
                    TargetDisplayName: email,
                    Details: new { attemptedEmail = email, reason = "IpThrottled" },
                    StatusCode: StatusCodes.Status429TooManyRequests,
                    ActorUserIdOverride: null,
                    ActorEmailOverride: email,
                    ActorDisplayNameOverride: null,
                    ActorRoleOverride: "Anonymous"),
                    cancellationToken);

                return Results.Json(
                    new { message = "Çok fazla hatalı giriş denemesi nedeniyle bu konumdan giriş geçici olarak kısıtlandı. Lütfen daha sonra tekrar deneyin." },
                    statusCode: StatusCodes.Status429TooManyRequests);
            }

            var user = await dbContext.Users
                .FirstOrDefaultAsync(u => u.Email == email, cancellationToken);

            if (user is null)
            {
                // Sabit zamanlı yanıt için sahte hash doğrulaması çalıştırılır.
                passwordHasher.VerifyHashedPassword(DummyUser, DummyPasswordHash, password);
                var isIpLocked = loginThrottle.RegisterFailure(email, clientIp);

                await auditLogService.WriteAsync(new AuditLogEntry(
                    Category: AuditLogCategory.Auth,
                    Action: isIpLocked ? "Auth.LoginBlocked" : "Auth.LoginFailed",
                    Summary: $"Başarısız giriş denemesi (geçersiz kimlik): {email}.",
                    Level: AuditLogLevel.Warning,
                    TargetType: "User",
                    TargetId: null,
                    TargetDisplayName: email,
                    Details: new { attemptedEmail = email, reason = isIpLocked ? "IpThrottled" : "InvalidCredentials" },
                    StatusCode: isIpLocked ? StatusCodes.Status429TooManyRequests : StatusCodes.Status401Unauthorized,
                    ActorUserIdOverride: null,
                    ActorEmailOverride: email,
                    ActorDisplayNameOverride: null,
                    ActorRoleOverride: "Anonymous"),
                    cancellationToken);

                return isIpLocked
                    ? Results.Json(
                        new { message = "Çok fazla hatalı giriş denemesi nedeniyle bu konumdan giriş geçici olarak kısıtlandı. Lütfen daha sonra tekrar deneyin." },
                        statusCode: StatusCodes.Status429TooManyRequests)
                    : Results.Unauthorized();
            }

            var now = DateTime.UtcNow;
            if (user.LockoutEndUtc.HasValue && user.LockoutEndUtc.Value > now)
            {
                passwordHasher.VerifyHashedPassword(DummyUser, DummyPasswordHash, password);
                var isIpLocked = loginThrottle.RegisterFailure(email, clientIp);

                await auditLogService.WriteAsync(new AuditLogEntry(
                    Category: AuditLogCategory.Auth,
                    Action: "Auth.LoginBlocked",
                    Summary: $"Genel kilit altındaki hesaba giriş denemesi: {user.Email}.",
                    Level: AuditLogLevel.Warning,
                    TargetType: "User",
                    TargetId: user.Id.ToString(),
                    TargetDisplayName: user.Email,
                    Details: new { attemptedEmail = user.Email, reason = "GlobalAccountLocked", lockoutEndUtc = user.LockoutEndUtc.Value },
                    StatusCode: isIpLocked ? StatusCodes.Status429TooManyRequests : StatusCodes.Status401Unauthorized,
                    ActorUserIdOverride: user.Id,
                    ActorEmailOverride: user.Email,
                    ActorDisplayNameOverride: user.DisplayName,
                    ActorRoleOverride: user.Role.ToString()),
                    cancellationToken);

                return isIpLocked
                    ? Results.Json(
                        new { message = "Çok fazla hatalı giriş denemesi nedeniyle bu konumdan giriş geçici olarak kısıtlandı. Lütfen daha sonra tekrar deneyin." },
                        statusCode: StatusCodes.Status429TooManyRequests)
                    : Results.Unauthorized();
            }

            var verifyResult = passwordHasher.VerifyHashedPassword(user, user.PasswordHash, password);
            if (verifyResult == PasswordVerificationResult.Failed)
            {
                var isIpLocked = loginThrottle.RegisterFailure(email, clientIp);

                user.FailedLoginAttempts++;
                var isGloballyLocked = user.FailedLoginAttempts >= MaxFailedLoginAttemptsGlobal;
                if (isGloballyLocked)
                {
                    user.LockoutEndUtc = now.Add(LockoutDuration);
                    user.FailedLoginAttempts = 0;
                }

                auditLogService.Stage(new AuditLogEntry(
                    Category: AuditLogCategory.Auth,
                    Action: isGloballyLocked ? "Auth.AccountLocked" : (isIpLocked ? "Auth.LoginBlocked" : "Auth.LoginFailed"),
                    Summary: isGloballyLocked
                        ? $"Çok sayıda ardışık hatalı giriş denemesi nedeniyle hesap geçici olarak kilitlendi: {user.Email}."
                        : $"Başarısız giriş denemesi (hatalı parola): {user.Email}.",
                    Level: AuditLogLevel.Warning,
                    TargetType: "User",
                    TargetId: user.Id.ToString(),
                    TargetDisplayName: user.Email,
                    Details: new
                    {
                        attemptedEmail = user.Email,
                        reason = isGloballyLocked ? "GlobalAccountLocked" : (isIpLocked ? "IpThrottled" : "InvalidCredentials"),
                        failedAttempts = user.FailedLoginAttempts,
                        lockoutEndUtc = user.LockoutEndUtc
                    },
                    StatusCode: isIpLocked ? StatusCodes.Status429TooManyRequests : StatusCodes.Status401Unauthorized,
                    ActorUserIdOverride: user.Id,
                    ActorEmailOverride: user.Email,
                    ActorDisplayNameOverride: user.DisplayName,
                    ActorRoleOverride: user.Role.ToString()));

                await dbContext.SaveChangesAsync(cancellationToken);

                return isIpLocked
                    ? Results.Json(
                        new { message = "Çok fazla hatalı giriş denemesi nedeniyle bu konumdan giriş geçici olarak kısıtlandı. Lütfen daha sonra tekrar deneyin." },
                        statusCode: StatusCodes.Status429TooManyRequests)
                    : Results.Unauthorized();
            }

            loginThrottle.Reset(email, clientIp);
            user.FailedLoginAttempts = 0;
            user.LockoutEndUtc = null;

            if (verifyResult == PasswordVerificationResult.SuccessRehashNeeded)
            {
                user.PasswordHash = passwordHasher.HashPassword(user, password);
            }

            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Auth,
                Action: "Auth.LoginSuccess",
                Summary: $"{user.DisplayName} ({user.Email}) oturum açtı.",
                Level: AuditLogLevel.Info,
                TargetType: "User",
                TargetId: user.Id.ToString(),
                TargetDisplayName: user.Email,
                Details: new { role = user.Role.ToString() },
                StatusCode: StatusCodes.Status200OK,
                ActorUserIdOverride: user.Id,
                ActorEmailOverride: user.Email,
                ActorDisplayNameOverride: user.DisplayName,
                ActorRoleOverride: user.Role.ToString()));

            await dbContext.SaveChangesAsync(cancellationToken);

            var (token, expiresAtUtc) = jwtTokenService.CreateToken(user);
            return Results.Ok(new AuthResponse(token, expiresAtUtc, UserProfileDto.FromEntity(user)));
        })
        .RequireRateLimiting("auth-login")
        .WithName("LoginUser");

        group.MapGet("/me", async (
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            CancellationToken cancellationToken) =>
        {
            var userIdRaw = principal.FindFirstValue(ClaimTypes.NameIdentifier);
            if (!Guid.TryParse(userIdRaw, out var userId))
            {
                return Results.Unauthorized();
            }

            var user = await dbContext.Users
                .AsNoTracking()
                .FirstOrDefaultAsync(u => u.Id == userId, cancellationToken);

            return user is null
                ? Results.Unauthorized()
                : Results.Ok(UserProfileDto.FromEntity(user));
        })
        .RequireAuthorization()
        .WithName("GetCurrentUser");

        group.MapPut("/me", async (
            UpdateProfileRequest request,
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            JwtTokenService jwtTokenService,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var userIdRaw = principal.FindFirstValue(ClaimTypes.NameIdentifier);
            if (!Guid.TryParse(userIdRaw, out var userId))
            {
                return Results.Unauthorized();
            }

            var displayName = request.DisplayName?.Trim() ?? string.Empty;
            if (string.IsNullOrWhiteSpace(displayName) || displayName.Length < 2 || displayName.Length > 100)
            {
                return Results.BadRequest(new { message = "Görünen ad 2 ile 100 karakter arasında olmalıdır." });
            }

            var user = await dbContext.Users
                .FirstOrDefaultAsync(u => u.Id == userId, cancellationToken);

            if (user is null)
            {
                return Results.Unauthorized();
            }

            var oldDisplayName = user.DisplayName;
            user.DisplayName = displayName;

            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Auth,
                Action: "Auth.ProfileUpdated",
                Summary: $"{user.Email} görünen adını güncelledi ('{oldDisplayName}' -> '{user.DisplayName}').",
                Level: AuditLogLevel.Info,
                TargetType: "User",
                TargetId: user.Id.ToString(),
                TargetDisplayName: user.Email,
                Details: new { oldDisplayName, newDisplayName = user.DisplayName },
                StatusCode: StatusCodes.Status200OK,
                ActorUserIdOverride: user.Id,
                ActorEmailOverride: user.Email,
                ActorDisplayNameOverride: user.DisplayName,
                ActorRoleOverride: user.Role.ToString()));

            await dbContext.SaveChangesAsync(cancellationToken);

            var (token, expiresAtUtc) = jwtTokenService.CreateToken(user);
            return Results.Ok(new AuthResponse(token, expiresAtUtc, UserProfileDto.FromEntity(user)));
        })
        .RequireAuthorization()
        .WithName("UpdateCurrentUserProfile");

        group.MapPost("/change-password", async (
            ChangePasswordRequest request,
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            IPasswordHasher<User> passwordHasher,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var userIdRaw = principal.FindFirstValue(ClaimTypes.NameIdentifier);
            if (!Guid.TryParse(userIdRaw, out var userId))
            {
                return Results.Unauthorized();
            }

            var currentPassword = request.CurrentPassword ?? string.Empty;
            var newPassword = request.NewPassword ?? string.Empty;

            if (string.IsNullOrWhiteSpace(currentPassword))
            {
                return Results.BadRequest(new { message = "Mevcut parola zorunludur." });
            }

            var newPasswordError = PasswordPolicy.Validate(newPassword);
            if (newPasswordError is not null)
            {
                return Results.BadRequest(new { message = newPasswordError });
            }

            if (currentPassword == newPassword)
            {
                return Results.BadRequest(new { message = "Yeni parola mevcut parolanızla aynı olamaz." });
            }

            var user = await dbContext.Users
                .FirstOrDefaultAsync(u => u.Id == userId, cancellationToken);

            if (user is null)
            {
                return Results.Unauthorized();
            }

            var verifyResult = passwordHasher.VerifyHashedPassword(user, user.PasswordHash, currentPassword);
            if (verifyResult == PasswordVerificationResult.Failed)
            {
                return Results.BadRequest(new { message = "Mevcut parolanız hatalı." });
            }

            user.PasswordHash = passwordHasher.HashPassword(user, newPassword);
            user.SecurityStamp = Guid.NewGuid().ToString("N");

            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Auth,
                Action: "Auth.PasswordChanged",
                Summary: $"{user.DisplayName} ({user.Email}) parolasını güncelledi.",
                Level: AuditLogLevel.Info,
                TargetType: "User",
                TargetId: user.Id.ToString(),
                TargetDisplayName: user.Email,
                Details: new { email = user.Email },
                StatusCode: StatusCodes.Status200OK,
                ActorUserIdOverride: user.Id,
                ActorEmailOverride: user.Email,
                ActorDisplayNameOverride: user.DisplayName,
                ActorRoleOverride: user.Role.ToString()));

            await dbContext.SaveChangesAsync(cancellationToken);

            return Results.Ok(new { message = "Parolanız başarıyla güncellendi." });
        })
        .RequireAuthorization()
        .RequireRateLimiting("auth-sensitive")
        .WithName("ChangeCurrentUserPassword");

        group.MapPost("/delete-account", async (
            DeleteAccountRequest request,
            ClaimsPrincipal principal,
            AppDbContext dbContext,
            IPasswordHasher<User> passwordHasher,
            LocalPhotoStorageService storageService,
            LocalVideoStorageService videoStorageService,
            AuditLogService auditLogService,
            CancellationToken cancellationToken) =>
        {
            var userIdRaw = principal.FindFirstValue(ClaimTypes.NameIdentifier);
            if (!Guid.TryParse(userIdRaw, out var userId))
            {
                return Results.Unauthorized();
            }

            var password = request.Password ?? string.Empty;
            if (string.IsNullOrWhiteSpace(password))
            {
                return Results.BadRequest(new { message = "Hesabı silmek için parolanızı girmelisiniz." });
            }

            var user = await dbContext.Users
                .FirstOrDefaultAsync(u => u.Id == userId, cancellationToken);

            if (user is null)
            {
                return Results.Unauthorized();
            }

            var verifyResult = passwordHasher.VerifyHashedPassword(user, user.PasswordHash, password);
            if (verifyResult == PasswordVerificationResult.Failed)
            {
                return Results.BadRequest(new { message = "Parolanız hatalı." });
            }

            if (user.Role == UserRole.Admin)
            {
                var otherAdminExists = await dbContext.Users
                    .AnyAsync(u => u.Role == UserRole.Admin && u.Id != user.Id, cancellationToken);

                if (!otherAdminExists)
                {
                    return Results.BadRequest(new { message = "Sistemdeki son yönetici hesabı silinemez." });
                }
            }

            var (orphanPhotoPaths, orphanVideoPaths) = await PreserveUserHistoryBeforeDeleteAsync(dbContext, user, cancellationToken);

            auditLogService.Stage(new AuditLogEntry(
                Category: AuditLogCategory.Auth,
                Action: "Auth.AccountDeleted",
                Summary: $"{user.DisplayName} ({user.Email}) kendi hesabını kalıcı olarak sildi.",
                Level: AuditLogLevel.Warning,
                TargetType: "User",
                TargetId: user.Id.ToString(),
                TargetDisplayName: user.Email,
                Details: new { email = user.Email, displayName = user.DisplayName, role = user.Role.ToString() },
                StatusCode: StatusCodes.Status200OK,
                ActorEmailOverride: user.Email,
                ActorDisplayNameOverride: user.DisplayName,
                ActorRoleOverride: user.Role.ToString(),
                SuppressActorUserId: true));

            dbContext.Users.Remove(user);
            await dbContext.SaveChangesAsync(cancellationToken);

            foreach (var path in orphanPhotoPaths)
            {
                storageService.TryDeleteLocalFile(path);
            }

            foreach (var path in orphanVideoPaths)
            {
                videoStorageService.TryDeleteLocalFile(path);
            }

            return Results.Ok(new { message = "Hesabınız kalıcı olarak silindi." });
        })
        .RequireAuthorization()
        .RequireRateLimiting("auth-sensitive")
        .WithName("DeleteCurrentUserAccount");

        return app;
    }

    internal static async Task<(List<string> PhotoPaths, List<string> VideoPaths)> PreserveUserHistoryBeforeDeleteAsync(
        AppDbContext dbContext,
        User user,
        CancellationToken cancellationToken)
    {
        var submittedPlaces = await dbContext.HistoricalPlaces
            .Include(p => p.Photos)
            .Include(p => p.Videos)
            .Where(p => p.SubmittedByUserId == user.Id)
            .ToListAsync(cancellationToken);

        var orphanPhotoPaths = new List<string>();
        var orphanVideoPaths = new List<string>();

        foreach (var place in submittedPlaces)
        {
            if (place.Status != ModerationStatus.Approved)
            {
                orphanPhotoPaths.AddRange(place.Photos.Select(p => p.AssetPath));
                orphanVideoPaths.AddRange(place.Videos.Select(v => v.VideoUrl));
                dbContext.HistoricalPlaces.Remove(place);
            }
            else
            {
                place.SubmittedByDisplayName = user.DisplayName;
                place.SubmittedByEmail = user.Email;
                place.SubmittedByUserId = null;
            }
        }

        var reviewedPlaces = await dbContext.HistoricalPlaces
            .Where(p => p.ReviewedByUserId == user.Id)
            .ToListAsync(cancellationToken);

        foreach (var place in reviewedPlaces)
        {
            place.ReviewedByDisplayName = user.DisplayName;
            place.ReviewedByUserId = null;
        }

        return (orphanPhotoPaths, orphanVideoPaths);
    }

    private static bool IsValidEmail(string email)
    {
        if (string.IsNullOrWhiteSpace(email) || email.Length > 256)
        {
            return false;
        }

        if (!MailAddress.TryCreate(email, out var address) ||
            !string.Equals(address.Address, email, StringComparison.OrdinalIgnoreCase))
        {
            return false;
        }

        var atIndex = email.IndexOf('@');
        if (atIndex <= 0 || atIndex >= email.Length - 1)
        {
            return false;
        }

        var domain = email[(atIndex + 1)..];
        return domain.Contains('.') && !domain.StartsWith('.') && !domain.EndsWith('.');
    }
}
