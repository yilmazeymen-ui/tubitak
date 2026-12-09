using backend.Models;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace backend.Data.Configurations;

public class PlaceVideoConfiguration : IEntityTypeConfiguration<PlaceVideo>
{
    public void Configure(EntityTypeBuilder<PlaceVideo> builder)
    {
        builder.ToTable("place_videos");

        builder.HasKey(v => v.Id);

        builder.Property(v => v.Id)
            .HasColumnName("id");

        builder.Property(v => v.PlaceId)
            .HasColumnName("place_id")
            .HasMaxLength(64)
            .IsRequired();

        builder.Property(v => v.Title)
            .HasColumnName("title")
            .HasMaxLength(200)
            .IsRequired();

        builder.Property(v => v.VideoUrl)
            .HasColumnName("video_url")
            .HasMaxLength(500)
            .IsRequired();

        builder.Property(v => v.Caption)
            .HasColumnName("caption")
            .HasMaxLength(500)
            .IsRequired();

        builder.Property(v => v.DurationSeconds)
            .HasColumnName("duration_seconds");

        builder.Property(v => v.FileSizeBytes)
            .HasColumnName("file_size_bytes");

        builder.Property(v => v.ContentType)
            .HasColumnName("content_type")
            .HasMaxLength(100);

        builder.Property(v => v.SortOrder)
            .HasColumnName("sort_order")
            .IsRequired();

        builder.Property(v => v.CreatedAtUtc)
            .HasColumnName("created_at_utc")
            .IsRequired();

        builder.Property(v => v.UpdatedAtUtc)
            .HasColumnName("updated_at_utc");

        builder.HasOne(v => v.Place)
            .WithMany(place => place.Videos)
            .HasForeignKey(v => v.PlaceId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasIndex(v => new { v.PlaceId, v.SortOrder });
    }
}
