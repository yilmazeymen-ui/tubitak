using backend.Dtos;

namespace backend.Services;

public static class SubmissionLimits
{
    public const int MaxNameLength = 200;
    public const int MaxSubtitleLength = 300;
    public const int MaxCategoryLength = 50;
    public const int MaxEraLength = 50;
    public const int MaxYearLabelLength = 100;
    public const int MaxTextFieldLength = 10_000;
    public const int MaxAddressLength = 500;
    public const int MaxSourcesCount = 20;
    public const int MaxSourceLength = 500;
    public const int MaxFilesPerRequest = 10;
    public const int MaxPhotosPerPlace = 20;
    public const int MaxPhotoUrlLength = 500;
    public const int MaxPhotoCaptionLength = 500;
    public const int MaxVideosPerPlace = 5;
    public const int MaxVideoTitleLength = 200;
    public const int MaxVideoUrlLength = 500;
    public const int MaxVideoCaptionLength = 500;
    public const int MaxRejectionReasonLength = 1000;
    public const int DefaultMaxOpenSubmissionsPerUser = 5;
    public const string DefaultSymbolType = "trojanHorse";

    private static readonly Dictionary<string, string> AllowedSymbolTypes = new(StringComparer.OrdinalIgnoreCase)
    {
        ["trojanHorse"] = "trojanHorse",
        ["clockTower"] = "clockTower",
        ["mosque"] = "mosque",
        ["bazaar"] = "bazaar",
        ["castle"] = "castle"
    };

    public static bool TryNormalizeSymbolType(string? raw, out string normalized)
    {
        if (string.IsNullOrWhiteSpace(raw))
        {
            normalized = DefaultSymbolType;
            return true;
        }

        if (AllowedSymbolTypes.TryGetValue(raw.Trim(), out var canonical))
        {
            normalized = canonical;
            return true;
        }

        normalized = string.Empty;
        return false;
    }

    public static string? ValidateSubmissionFields(
        int cityId,
        string? name,
        string? subtitle,
        string? category,
        string? era,
        string? yearLabel,
        double latitude,
        double longitude,
        string? symbolType,
        string? summary,
        string? history,
        string? culturalNote,
        string? address,
        IReadOnlyList<string>? sources = null)
    {
        if (cityId < 1 || cityId > 81)
        {
            return "İl kodu 1 ile 81 arasında olmalıdır.";
        }

        if (string.IsNullOrWhiteSpace(name) || name.Trim().Length > MaxNameLength)
        {
            return $"Mekan adı zorunludur ve en fazla {MaxNameLength} karakter olabilir.";
        }

        if (string.IsNullOrWhiteSpace(subtitle) || subtitle.Trim().Length > MaxSubtitleLength)
        {
            return $"Alt başlık zorunludur ve en fazla {MaxSubtitleLength} karakter olabilir.";
        }

        if (string.IsNullOrWhiteSpace(category) || category.Trim().Length > MaxCategoryLength)
        {
            return $"Kategori zorunludur ve en fazla {MaxCategoryLength} karakter olabilir.";
        }

        if (string.IsNullOrWhiteSpace(era) || era.Trim().Length > MaxEraLength)
        {
            return $"Dönem (era) bilgisi zorunludur ve en fazla {MaxEraLength} karakter olabilir.";
        }

        if (!string.IsNullOrEmpty(yearLabel) && yearLabel.Trim().Length > MaxYearLabelLength)
        {
            return $"Yıl etiketi en fazla {MaxYearLabelLength} karakter olabilir.";
        }

        if (double.IsNaN(latitude) || double.IsInfinity(latitude) ||
            double.IsNaN(longitude) || double.IsInfinity(longitude) ||
            latitude is < -90 or > 90 || longitude is < -180 or > 180)
        {
            return "Geçerli enlem (-90..90) ve boylam (-180..180) değerleri giriniz.";
        }

        if (!TryNormalizeSymbolType(symbolType, out _))
        {
            return "Geçersiz simge türü. İzin verilen değerler: trojanHorse, clockTower, mosque, bazaar, castle.";
        }

        if (string.IsNullOrWhiteSpace(summary) || summary.Trim().Length > MaxTextFieldLength)
        {
            return $"Özet açıklaması zorunludur ve en fazla {MaxTextFieldLength} karakter olabilir.";
        }

        if (!string.IsNullOrEmpty(history) && history.Trim().Length > MaxTextFieldLength)
        {
            return $"Tarihçe alanı en fazla {MaxTextFieldLength} karakter olabilir.";
        }

        if (!string.IsNullOrEmpty(culturalNote) && culturalNote.Trim().Length > MaxTextFieldLength)
        {
            return $"Kültürel not alanı en fazla {MaxTextFieldLength} karakter olabilir.";
        }

        if (string.IsNullOrWhiteSpace(address) || address.Trim().Length > MaxAddressLength)
        {
            return $"Adres bilgisi zorunludur ve en fazla {MaxAddressLength} karakter olabilir.";
        }

        if (sources is not null)
        {
            var nonEmptySources = sources
                .Where(s => !string.IsNullOrWhiteSpace(s))
                .Select(s => s.Trim())
                .ToList();

            if (nonEmptySources.Count > MaxSourcesCount)
            {
                return $"En fazla {MaxSourcesCount} kaynak eklenebilir.";
            }

            if (nonEmptySources.Any(s => s.Length > MaxSourceLength))
            {
                return $"Her bir kaynak en fazla {MaxSourceLength} karakter olabilir.";
            }
        }

        return null;
    }

    public static string? ValidateExternalPhotoUrl(string? rawUrl, out string normalizedUrl)
    {
        normalizedUrl = string.Empty;
        var trimmed = rawUrl?.Trim() ?? string.Empty;

        if (string.IsNullOrWhiteSpace(trimmed))
        {
            return "Geçerli bir https fotoğraf URL'si giriniz.";
        }

        if (trimmed.Length > MaxPhotoUrlLength)
        {
            return $"Fotoğraf URL'si en fazla {MaxPhotoUrlLength} karakter olabilir.";
        }

        if (!Uri.TryCreate(trimmed, UriKind.Absolute, out var uri) ||
            uri.Scheme != Uri.UriSchemeHttps)
        {
            return "Fotoğraf URL'si geçerli bir https adresi olmalıdır.";
        }

        var canonical = uri.ToString();
        if (canonical.Length > MaxPhotoUrlLength)
        {
            return $"Fotoğraf URL'si en fazla {MaxPhotoUrlLength} karakter olabilir.";
        }

        normalizedUrl = canonical;
        return null;
    }

    public static string? ValidateCaption(string? caption)
    {
        if (!string.IsNullOrEmpty(caption) && caption.Trim().Length > MaxPhotoCaptionLength)
        {
            return $"Fotoğraf açıklaması en fazla {MaxPhotoCaptionLength} karakter olabilir.";
        }

        return null;
    }

    public static string? ValidateExternalPhotos(
        IReadOnlyList<ExternalPhotoInput>? externalPhotos,
        int existingPhotoCount,
        out List<(string Url, string Caption)> validated)
    {
        validated = [];
        if (externalPhotos is null || externalPhotos.Count == 0)
        {
            return null;
        }

        foreach (var photo in externalPhotos)
        {
            if (string.IsNullOrWhiteSpace(photo.Url))
            {
                continue;
            }

            var urlError = ValidateExternalPhotoUrl(photo.Url, out var normalizedUrl);
            if (urlError is not null)
            {
                return urlError;
            }

            var captionError = ValidateCaption(photo.Caption);
            if (captionError is not null)
            {
                return captionError;
            }

            validated.Add((normalizedUrl, photo.Caption?.Trim() ?? string.Empty));
        }

        if (existingPhotoCount + validated.Count > MaxPhotosPerPlace)
        {
            return $"Bir mekan için en fazla {MaxPhotosPerPlace} fotoğraf eklenebilir.";
        }

        return null;
    }

    public static string? ValidateExternalVideoUrl(string? rawUrl, out string normalizedUrl)
    {
        normalizedUrl = string.Empty;
        var trimmed = rawUrl?.Trim() ?? string.Empty;

        if (string.IsNullOrWhiteSpace(trimmed))
        {
            return "Geçerli bir https video URL'si giriniz.";
        }

        if (trimmed.Length > MaxVideoUrlLength)
        {
            return $"Video URL'si en fazla {MaxVideoUrlLength} karakter olabilir.";
        }

        if (!Uri.TryCreate(trimmed, UriKind.Absolute, out var uri) ||
            uri.Scheme != Uri.UriSchemeHttps)
        {
            return "Video URL'si geçerli bir https adresi olmalıdır.";
        }

        var canonical = uri.ToString();
        if (canonical.Length > MaxVideoUrlLength)
        {
            return $"Video URL'si en fazla {MaxVideoUrlLength} karakter olabilir.";
        }

        normalizedUrl = canonical;
        return null;
    }

    public static string? ValidateVideoTitle(string? title)
    {
        if (string.IsNullOrWhiteSpace(title) || title.Trim().Length > MaxVideoTitleLength)
        {
            return $"Video başlığı zorunludur ve en fazla {MaxVideoTitleLength} karakter olabilir.";
        }

        return null;
    }

    public static string? ValidateVideoCaption(string? caption)
    {
        if (!string.IsNullOrEmpty(caption) && caption.Trim().Length > MaxVideoCaptionLength)
        {
            return $"Video açıklaması en fazla {MaxVideoCaptionLength} karakter olabilir.";
        }

        return null;
    }
}
