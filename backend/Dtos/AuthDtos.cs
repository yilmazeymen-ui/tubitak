using backend.Models;

namespace backend.Dtos;

public record SendRegisterCodeRequest(
    string Email
);

public record SendRegisterCodeResponse(
    string Message,
    int ExpiresInSeconds,
    int ResendAfterSeconds
);

public record RegisterRequest(
    string Email,
    string DisplayName,
    string Password,
    string Code
);

public record LoginRequest(
    string Email,
    string Password
);

public record UserProfileDto(
    Guid Id,
    string Email,
    string DisplayName,
    string Role,
    DateTime CreatedAtUtc
)
{
    public static UserProfileDto FromEntity(User user) =>
        new(user.Id, user.Email, user.DisplayName, user.Role.ToString(), user.CreatedAtUtc);
}

public record AuthResponse(
    string Token,
    DateTime ExpiresAtUtc,
    UserProfileDto User
);

public record UpdateProfileRequest(
    string DisplayName
);

public record ChangePasswordRequest(
    string CurrentPassword,
    string NewPassword
);

public record DeactivateAccountRequest(
    string Password
);
