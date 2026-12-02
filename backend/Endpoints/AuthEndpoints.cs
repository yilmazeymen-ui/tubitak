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
    public static IEndpointRouteBuilder MapAuthEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/auth").WithTags("Auth");

        group.MapPost("/register", async (
            RegisterRequest request,
            AppDbContext dbContext,
            IPasswordHasher<User> passwordHasher,
            JwtTokenService jwtTokenService,
            CancellationToken cancellationToken) =>
        {
            var email = request.Email?.Trim().ToLowerInvariant() ?? string.Empty;
            var displayName = request.DisplayName?.Trim() ?? string.Empty;
            var password = request.Password ?? string.Empty;

            if (string.IsNullOrWhiteSpace(email) || !email.Contains('@') || email.Length > 256)
            {
                return Results.BadRequest(new { message = "Geçerli bir e-posta adresi giriniz." });
            }

            if (string.IsNullOrWhiteSpace(displayName) || displayName.Length < 2 || displayName.Length > 100)
            {
                return Results.BadRequest(new { message = "Görünen ad 2 ile 100 karakter arasında olmalıdır." });
            }

            if (password.Length < 6)
            {
                return Results.BadRequest(new { message = "Parola en az 6 karakter olmalıdır." });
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
                IsActive = true,
                CreatedAtUtc = DateTime.UtcNow
            };
            user.PasswordHash = passwordHasher.HashPassword(user, password);

            dbContext.Users.Add(user);
            await dbContext.SaveChangesAsync(cancellationToken);

            var (token, expiresAtUtc) = jwtTokenService.CreateToken(user);
            return Results.Created("/api/auth/me", new AuthResponse(token, expiresAtUtc, UserProfileDto.FromEntity(user)));
        })
        .WithName("RegisterUser");

        group.MapPost("/login", async (
            LoginRequest request,
            AppDbContext dbContext,
            IPasswordHasher<User> passwordHasher,
            JwtTokenService jwtTokenService,
            CancellationToken cancellationToken) =>
        {
            var email = request.Email?.Trim().ToLowerInvariant() ?? string.Empty;
            var password = request.Password ?? string.Empty;

            if (string.IsNullOrWhiteSpace(email) || string.IsNullOrWhiteSpace(password))
            {
                return Results.BadRequest(new { message = "E-posta ve parola zorunludur." });
            }

            var user = await dbContext.Users
                .FirstOrDefaultAsync(u => u.Email == email, cancellationToken);

            if (user is null || !user.IsActive)
            {
                return Results.Unauthorized();
            }

            var verifyResult = passwordHasher.VerifyHashedPassword(user, user.PasswordHash, password);
            if (verifyResult == PasswordVerificationResult.Failed)
            {
                return Results.Unauthorized();
            }

            if (verifyResult == PasswordVerificationResult.SuccessRehashNeeded)
            {
                user.PasswordHash = passwordHasher.HashPassword(user, password);
                await dbContext.SaveChangesAsync(cancellationToken);
            }

            var (token, expiresAtUtc) = jwtTokenService.CreateToken(user);
            return Results.Ok(new AuthResponse(token, expiresAtUtc, UserProfileDto.FromEntity(user)));
        })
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
                .FirstOrDefaultAsync(u => u.Id == userId && u.IsActive, cancellationToken);

            return user is null
                ? Results.Unauthorized()
                : Results.Ok(UserProfileDto.FromEntity(user));
        })
        .RequireAuthorization()
        .WithName("GetCurrentUser");

        return app;
    }
}
