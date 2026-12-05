namespace backend.Services;

public class LocalAudioStorageService(IWebHostEnvironment environment, IConfiguration configuration)
{
    private static readonly HashSet<string> AllowedExtensions = new(StringComparer.OrdinalIgnoreCase)
    {
        ".mp3",
        ".m4a",
        ".wav",
        ".ogg"
    };

    private static readonly HashSet<string> AllowedContentTypes = new(StringComparer.OrdinalIgnoreCase)
    {
        "audio/mpeg",
        "audio/mp3",
        "audio/mp4",
        "audio/x-m4a",
        "audio/m4a",
        "audio/aac",
        "audio/wav",
        "audio/x-wav",
        "audio/wave",
        "audio/ogg",
        "application/ogg"
    };

    private long MaxFileSizeBytes =>
        configuration.GetValue<long?>("Upload:MaxAudioFileSizeBytes") ?? 25 * 1024 * 1024;

    public async Task<(string? RelativeUrl, string? ContentType, long FileSizeBytes, string? Error)> SaveAudioAsync(
        IFormFile file,
        CancellationToken cancellationToken)
    {
        if (file.Length == 0)
        {
            return (null, null, 0, "Boş ses dosyası yüklenemez.");
        }

        if (file.Length > MaxFileSizeBytes)
        {
            var maxMb = Math.Round(MaxFileSizeBytes / (1024.0 * 1024.0), 1);
            return (null, null, 0, $"Ses dosyası boyutu en fazla {maxMb} MB olabilir.");
        }

        var extension = Path.GetExtension(file.FileName);
        if (string.IsNullOrWhiteSpace(extension) || !AllowedExtensions.Contains(extension))
        {
            return (null, null, 0, "Yalnızca .mp3, .m4a, .wav ve .ogg formatındaki ses dosyaları yüklenebilir.");
        }

        if (!string.IsNullOrWhiteSpace(file.ContentType) &&
            !string.Equals(file.ContentType, "application/octet-stream", StringComparison.OrdinalIgnoreCase) &&
            !AllowedContentTypes.Contains(file.ContentType))
        {
            return (null, null, 0, "Geçersiz ses içerik tipi. Yalnızca MP3, M4A, WAV veya OGG yüklenebilir.");
        }

        if (!await HasValidAudioSignatureAsync(file, extension, cancellationToken))
        {
            return (null, null, 0, "Dosya içeriği geçerli bir MP3, M4A, WAV veya OGG ses dosyası ile eşleşmiyor.");
        }

        var webRoot = string.IsNullOrWhiteSpace(environment.WebRootPath)
            ? Path.Combine(environment.ContentRootPath, "wwwroot")
            : environment.WebRootPath;

        var targetDir = Path.Combine(webRoot, "uploads", "audio");
        Directory.CreateDirectory(targetDir);

        var normalizedExt = extension.ToLowerInvariant();
        var fileName = $"{Guid.NewGuid():N}{normalizedExt}";
        var fullPath = Path.Combine(targetDir, fileName);

        await using var stream = new FileStream(fullPath, FileMode.CreateNew, FileAccess.Write, FileShare.None);
        await file.CopyToAsync(stream, cancellationToken);

        var contentType = ResolveCanonicalContentType(normalizedExt);
        return ($"/uploads/audio/{fileName}", contentType, file.Length, null);
    }

    public void TryDeleteLocalFile(string? audioUrl)
    {
        if (string.IsNullOrWhiteSpace(audioUrl) || !audioUrl.StartsWith("/uploads/audio/", StringComparison.OrdinalIgnoreCase))
        {
            return;
        }

        var webRoot = string.IsNullOrWhiteSpace(environment.WebRootPath)
            ? Path.Combine(environment.ContentRootPath, "wwwroot")
            : environment.WebRootPath;

        var relative = audioUrl.TrimStart('/').Replace('/', Path.DirectorySeparatorChar);
        var fullPath = Path.GetFullPath(Path.Combine(webRoot, relative));
        var audioRoot = Path.GetFullPath(Path.Combine(webRoot, "uploads", "audio"));

        if (!fullPath.StartsWith(audioRoot, StringComparison.OrdinalIgnoreCase))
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
        ".mp3" => "audio/mpeg",
        ".m4a" => "audio/mp4",
        ".wav" => "audio/wav",
        ".ogg" => "audio/ogg",
        _ => "application/octet-stream"
    };

    private static async Task<bool> HasValidAudioSignatureAsync(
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

        if (extension.Equals(".mp3", StringComparison.OrdinalIgnoreCase))
        {
            // ID3 tag ("ID3") veya MPEG frame sync (0xFF 0xE0 maskesi)
            var hasId3 = totalRead >= 3 && header[0] == (byte)'I' && header[1] == (byte)'D' && header[2] == (byte)'3';
            var hasFrameSync = totalRead >= 2 && header[0] == 0xFF && (header[1] & 0xE0) == 0xE0;
            return hasId3 || hasFrameSync;
        }

        if (extension.Equals(".wav", StringComparison.OrdinalIgnoreCase))
        {
            return totalRead >= 12 &&
                   header[0] == (byte)'R' && header[1] == (byte)'I' && header[2] == (byte)'F' && header[3] == (byte)'F' &&
                   header[8] == (byte)'W' && header[9] == (byte)'A' && header[10] == (byte)'V' && header[11] == (byte)'E';
        }

        if (extension.Equals(".ogg", StringComparison.OrdinalIgnoreCase))
        {
            return totalRead >= 4 &&
                   header[0] == (byte)'O' && header[1] == (byte)'g' && header[2] == (byte)'g' && header[3] == (byte)'S';
        }

        if (extension.Equals(".m4a", StringComparison.OrdinalIgnoreCase))
        {
            // ISO BMFF box: bytes 4..7 == "ftyp"
            return totalRead >= 8 &&
                   header[4] == (byte)'f' && header[5] == (byte)'t' && header[6] == (byte)'y' && header[7] == (byte)'p';
        }

        return false;
    }
}
