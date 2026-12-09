namespace backend.Services;

public class LocalVideoStorageService(IWebHostEnvironment environment, IConfiguration configuration)
{
    public const long DefaultMaxVideoFileSizeBytes = 500L * 1024 * 1024;

    private static readonly HashSet<string> AllowedExtensions = new(StringComparer.OrdinalIgnoreCase)
    {
        ".mp4",
        ".webm",
        ".mov"
    };

    private static readonly HashSet<string> AllowedContentTypes = new(StringComparer.OrdinalIgnoreCase)
    {
        "video/mp4",
        "video/webm",
        "video/quicktime",
        "video/x-m4v"
    };

    public long MaxFileSizeBytes =>
        configuration.GetValue<long?>("Upload:MaxVideoFileSizeBytes") ?? DefaultMaxVideoFileSizeBytes;

    public async Task<(string? RelativeUrl, string? ContentType, long FileSizeBytes, string? Error)> SavePlaceVideoAsync(
        string placeId,
        IFormFile file,
        CancellationToken cancellationToken)
    {
        if (file.Length == 0)
        {
            return (null, null, 0, "Boş video dosyası yüklenemez.");
        }

        if (file.Length > MaxFileSizeBytes)
        {
            var maxMb = Math.Round(MaxFileSizeBytes / (1024.0 * 1024.0), 1);
            return (null, null, 0, $"Video dosyası boyutu en fazla {maxMb} MB olabilir.");
        }

        var extension = Path.GetExtension(file.FileName);
        if (string.IsNullOrWhiteSpace(extension) || !AllowedExtensions.Contains(extension))
        {
            return (null, null, 0, "Yalnızca .mp4, .webm ve .mov formatındaki videolar yüklenebilir.");
        }

        if (!string.IsNullOrWhiteSpace(file.ContentType) &&
            !string.Equals(file.ContentType, "application/octet-stream", StringComparison.OrdinalIgnoreCase) &&
            !AllowedContentTypes.Contains(file.ContentType))
        {
            return (null, null, 0, "Geçersiz video içerik tipi. Yalnızca MP4, WebM veya MOV yüklenebilir.");
        }

        if (!await HasValidVideoSignatureAsync(file, extension, cancellationToken))
        {
            return (null, null, 0, "Dosya içeriği geçerli bir MP4, WebM veya MOV video dosyası ile eşleşmiyor.");
        }

        var safePlaceId = Path.GetFileName(placeId);
        var webRoot = string.IsNullOrWhiteSpace(environment.WebRootPath)
            ? Path.Combine(environment.ContentRootPath, "wwwroot")
            : environment.WebRootPath;

        var targetDir = Path.Combine(webRoot, "uploads", "videos", safePlaceId);
        Directory.CreateDirectory(targetDir);

        var normalizedExt = extension.ToLowerInvariant();
        var fileName = $"{Guid.NewGuid():N}{normalizedExt}";
        var fullPath = Path.Combine(targetDir, fileName);

        await using var stream = new FileStream(fullPath, FileMode.CreateNew, FileAccess.Write, FileShare.None);
        await file.CopyToAsync(stream, cancellationToken);

        var contentType = ResolveCanonicalContentType(normalizedExt);
        return ($"/uploads/videos/{safePlaceId}/{fileName}", contentType, file.Length, null);
    }

    public void TryDeleteLocalFile(string? videoUrl)
    {
        if (string.IsNullOrWhiteSpace(videoUrl) || !videoUrl.StartsWith("/uploads/videos/", StringComparison.OrdinalIgnoreCase))
        {
            return;
        }

        var webRoot = string.IsNullOrWhiteSpace(environment.WebRootPath)
            ? Path.Combine(environment.ContentRootPath, "wwwroot")
            : environment.WebRootPath;

        var relative = videoUrl.TrimStart('/').Replace('/', Path.DirectorySeparatorChar);
        var fullPath = Path.GetFullPath(Path.Combine(webRoot, relative));
        var videosRoot = Path.GetFullPath(Path.Combine(webRoot, "uploads", "videos"));

        if (!fullPath.StartsWith(videosRoot, StringComparison.OrdinalIgnoreCase))
        {
            return;
        }

        if (File.Exists(fullPath))
        {
            File.Delete(fullPath);
        }
    }

    private static string ResolveCanonicalContentType(string extension) => extension switch
    {
        ".mp4" => "video/mp4",
        ".webm" => "video/webm",
        ".mov" => "video/quicktime",
        _ => "application/octet-stream"
    };

    private static async Task<bool> HasValidVideoSignatureAsync(
        IFormFile file,
        string extension,
        CancellationToken cancellationToken)
    {
        var header = new byte[12];
        await using var stream = file.OpenReadStream();
        var totalRead = 0;
        while (totalRead < header.Length)
        {
            var read = await stream.ReadAsync(header.AsMemory(totalRead, header.Length - totalRead), cancellationToken);
            if (read == 0)
            {
                break;
            }

            totalRead += read;
        }

        if (extension.Equals(".webm", StringComparison.OrdinalIgnoreCase))
        {
            // EBML header: 0x1A 0x45 0xDF 0xA3
            return totalRead >= 4 &&
                   header[0] == 0x1A && header[1] == 0x45 && header[2] == 0xDF && header[3] == 0xA3;
        }

        if (extension.Equals(".mp4", StringComparison.OrdinalIgnoreCase))
        {
            // ISO BMFF box: bytes 4..7 == "ftyp"
            return totalRead >= 8 &&
                   header[4] == (byte)'f' && header[5] == (byte)'t' && header[6] == (byte)'y' && header[7] == (byte)'p';
        }

        if (extension.Equals(".mov", StringComparison.OrdinalIgnoreCase))
        {
            if (totalRead < 8)
            {
                return false;
            }

            // QuickTime / ISO BMFF atom types at bytes 4..7: ftyp, moov, mdat, wide, free
            var atom = System.Text.Encoding.ASCII.GetString(header, 4, 4);
            return atom is "ftyp" or "moov" or "mdat" or "wide" or "free";
        }

        return false;
    }
}
