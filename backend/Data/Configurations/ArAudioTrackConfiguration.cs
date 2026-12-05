using backend.Models;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace backend.Data.Configurations;

public class ArAudioTrackConfiguration : IEntityTypeConfiguration<ArAudioTrack>
{
    public void Configure(EntityTypeBuilder<ArAudioTrack> builder)
    {
        builder.ToTable("ar_audio_tracks");

        builder.HasKey(t => t.Id);

        builder.Property(t => t.Id)
            .HasColumnName("id");

        builder.Property(t => t.Title)
            .HasColumnName("title")
            .HasMaxLength(200)
            .IsRequired();

        builder.Property(t => t.Description)
            .HasColumnName("description")
            .HasMaxLength(1000);

        builder.Property(t => t.AudioUrl)
            .HasColumnName("audio_url")
            .HasMaxLength(500)
            .IsRequired();

        builder.Property(t => t.DurationSeconds)
            .HasColumnName("duration_seconds");

        builder.Property(t => t.FileSizeBytes)
            .HasColumnName("file_size_bytes");

        builder.Property(t => t.ContentType)
            .HasColumnName("content_type")
            .HasMaxLength(100);

        builder.Property(t => t.CreatedAtUtc)
            .HasColumnName("created_at_utc")
            .IsRequired();

        builder.Property(t => t.UpdatedAtUtc)
            .HasColumnName("updated_at_utc");

        builder.HasIndex(t => t.CreatedAtUtc);
    }
}
