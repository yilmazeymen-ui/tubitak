using backend.Models;
using Microsoft.EntityFrameworkCore;

namespace backend.Data;

public class AppDbContext(DbContextOptions<AppDbContext> options) : DbContext(options)
{
    public DbSet<City> Cities => Set<City>();
    public DbSet<User> Users => Set<User>();
    public DbSet<HistoricalPlace> HistoricalPlaces => Set<HistoricalPlace>();
    public DbSet<PlacePhoto> PlacePhotos => Set<PlacePhoto>();
    public DbSet<PlaceVideo> PlaceVideos => Set<PlaceVideo>();
    public DbSet<PlaceSource> PlaceSources => Set<PlaceSource>();
    public DbSet<ArAudioTrack> ArAudioTracks => Set<ArAudioTrack>();
    public DbSet<ArFocusCue> ArFocusCues => Set<ArFocusCue>();
    public DbSet<AuditLog> AuditLogs => Set<AuditLog>();
    public DbSet<EmailVerificationCode> EmailVerificationCodes => Set<EmailVerificationCode>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);
        modelBuilder.ApplyConfigurationsFromAssembly(typeof(AppDbContext).Assembly);
    }
}
