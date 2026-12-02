using System.Text;

namespace backend.Services;

public static class SlugHelper
{
    public static string GeneratePlaceId(string name)
    {
        var normalized = NormalizeTurkish(name);
        var sb = new StringBuilder();
        var prevUnderscore = false;

        foreach (var ch in normalized)
        {
            if (char.IsLetterOrDigit(ch))
            {
                sb.Append(ch);
                prevUnderscore = false;
            }
            else if (!prevUnderscore && sb.Length > 0)
            {
                sb.Append('_');
                prevUnderscore = true;
            }

            if (sb.Length >= 48)
            {
                break;
            }
        }

        var slug = sb.ToString().Trim('_');
        if (string.IsNullOrWhiteSpace(slug))
        {
            slug = "place";
        }

        var suffix = Guid.NewGuid().ToString("N")[..8];
        return $"{slug}_{suffix}";
    }

    private static string NormalizeTurkish(string input)
    {
        var sb = new StringBuilder(input.Length);
        foreach (var ch in input.Trim())
        {
            sb.Append(ch switch
            {
                'ç' or 'Ç' => 'c',
                'ğ' or 'Ğ' => 'g',
                'ı' or 'İ' => 'i',
                'ö' or 'Ö' => 'o',
                'ş' or 'Ş' => 's',
                'ü' or 'Ü' => 'u',
                _ => char.ToLowerInvariant(ch)
            });
        }

        return sb.ToString();
    }
}
