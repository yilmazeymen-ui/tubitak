namespace backend.Services;

public static class PasswordPolicy
{
    public const int MinLength = 8;
    public const int MaxLength = 128;

    /// <summary>
    /// Validates password strength and returns a localized error message if invalid, or null if valid.
    /// </summary>
    public static string? Validate(string? password)
    {
        if (string.IsNullOrEmpty(password) || password.Length < MinLength)
        {
            return $"Parola en az {MinLength} karakter olmalıdır.";
        }

        if (password.Length > MaxLength)
        {
            return $"Parola en fazla {MaxLength} karakter olabilir.";
        }

        var hasUpper = false;
        var hasLower = false;
        var hasDigit = false;

        foreach (var ch in password)
        {
            if (char.IsUpper(ch)) hasUpper = true;
            else if (char.IsLower(ch)) hasLower = true;
            else if (char.IsDigit(ch)) hasDigit = true;

            if (hasUpper && hasLower && hasDigit)
            {
                return null;
            }
        }

        return "Parola en az 1 büyük harf, 1 küçük harf ve 1 rakam içermelidir.";
    }
}
