namespace backend.Services;

public class LocalPhotoStorageService(IWebHostEnvironment environment, IConfiguration configuration)
{
    private static readonly HashSet<string> AllowedExtensions = new(StringComparer.OrdinalIgnoreCase)
    {
        ".jpg",
        ".jpeg",
        ".png",
        ".webp"
    };

    private static readonly HashSet<string> AllowedContentTypes = new(StringComparer.OrdinalIgnoreCase)
    {
        "image/jpeg",
        "image/png",
        "image/webp"
    };

    private long MaxFileSizeBytes =>
        configuration.GetValue<long?>("Upload:MaxFileSizeBytes") ?? 5 * 1024 * 1024;

    public async Task<(string? RelativeUrl, string? Error)> SavePlacePhotoAsync(
        string placeId,
        IFormFile file,
        CancellationToken cancellationToken)
    {
        if (file.Length == 0)
        {
            return (null, "Boş dosya yüklenemez.");
        }

        if (file.Length > MaxFileSizeBytes)
        {
            var maxMb = Math.Round(MaxFileSizeBytes / (1024.0 * 1024.0), 1);
            return (null, $"Dosya boyutu en fazla {maxMb} MB olabilir.");
        }

        var extension = Path.GetExtension(file.FileName);
        if (string.IsNullOrWhiteSpace(extension) || !AllowedExtensions.Contains(extension))
        {
            return (null, "Yalnızca .jpg, .jpeg, .png ve .webp formatındaki görseller yüklenebilir.");
        }

        if (!string.IsNullOrWhiteSpace(file.ContentType) &&
            !string.Equals(file.ContentType, "application/octet-stream", StringComparison.OrdinalIgnoreCase) &&
            !AllowedContentTypes.Contains(file.ContentType))
        {
            return (null, "Geçersiz dosya içerik tipi. Yalnızca JPEG, PNG veya WebP yüklenebilir.");
        }

        var safePlaceId = Path.GetFileName(placeId);
        var webRoot = string.IsNullOrWhiteSpace(environment.WebRootPath)
            ? Path.Combine(environment.ContentRootPath, "wwwroot")
            : environment.WebRootPath;

        var targetDir = Path.Combine(webRoot, "uploads", "places", safePlaceId);
        Directory.CreateDirectory(targetDir);

        var fileName = $"{Guid.NewGuid():N}{extension.ToLowerInvariant()}";
        var fullPath = Path.Combine(targetDir, fileName);

        await using var stream = new FileStream(fullPath, FileMode.CreateNew, FileAccess.Write, FileShare.None);
        await file.CopyToAsync(stream, cancellationToken);

        return ($"/uploads/places/{safePlaceId}/{fileName}", null);
    }

    public void TryDeleteLocalFile(string assetPath)
    {
        if (string.IsNullOrWhiteSpace(assetPath) || !assetPath.StartsWith("/uploads/", StringComparison.OrdinalIgnoreCase))
        {
            return;
        }

        var webRoot = string.IsNullOrWhiteSpace(environment.WebRootPath)
            ? Path.Combine(environment.ContentRootPath, "wwwroot")
            : environment.WebRootPath;

        var relative = assetPath.TrimStart('/').Replace('/', Path.DirectorySeparatorChar);
        var fullPath = Path.GetFullPath(Path.Combine(webRoot, relative));
        var uploadsRoot = Path.GetFullPath(Path.Combine(webRoot, "uploads"));

        if (!fullPath.StartsWith(uploadsRoot, StringComparison.OrdinalIgnoreCase))
        {
            return;
        }

        if (File.Exists(fullPath))
        {
            File.Delete(fullPath);
        }
    }
}
