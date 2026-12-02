using backend.Models;

namespace backend.Dtos;

public record RegisterRequest(
    string Email,
    string DisplayName,
    string Password
);

public record LoginRequest(
    string Email,
    string Password
);

public record UserProfileDto(
    Guid Id,
    string Email,
    string DisplayName,
    string Role
)
{
    public static UserProfileDto FromEntity(User user) =>
        new(user.Id, user.Email, user.DisplayName, user.Role.ToString());
}

public record AuthResponse(
    string Token,
    DateTime ExpiresAtUtc,
    UserProfileDto User
);
