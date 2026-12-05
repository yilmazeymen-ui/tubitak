using backend.Models;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace backend.Data.Configurations;

public class ArFocusCueConfiguration : IEntityTypeConfiguration<ArFocusCue>
{
    public void Configure(EntityTypeBuilder<ArFocusCue> builder)
    {
        builder.ToTable("ar_focus_cues");

        builder.HasKey(c => c.Id);

        builder.Property(c => c.Id)
            .HasColumnName("id");

        builder.Property(c => c.PlaceId)
            .HasColumnName("place_id")
            .HasMaxLength(64)
            .IsRequired();

        builder.Property(c => c.StartSeconds)
            .HasColumnName("start_seconds")
            .IsRequired();

        builder.Property(c => c.EndSeconds)
            .HasColumnName("end_seconds");

        builder.Property(c => c.Title)
            .HasColumnName("title")
            .HasMaxLength(160)
            .IsRequired();

        builder.Property(c => c.InstructionText)
            .HasColumnName("instruction_text")
            .HasMaxLength(400);

        builder.Property(c => c.TargetType)
            .HasColumnName("target_type")
            .HasMaxLength(20)
            .HasDefaultValue("customPoint")
            .IsRequired();

        builder.Property(c => c.TargetPlaceId)
            .HasColumnName("target_place_id")
            .HasMaxLength(64);

        builder.Property(c => c.Latitude)
            .HasColumnName("latitude");

        builder.Property(c => c.Longitude)
            .HasColumnName("longitude");

        builder.Property(c => c.HeightMeters)
            .HasColumnName("height_meters")
            .HasDefaultValue(2.0)
            .IsRequired();

        builder.Property(c => c.AccentColorHex)
            .HasColumnName("accent_color_hex")
            .HasMaxLength(16);

        builder.Property(c => c.SortOrder)
            .HasColumnName("sort_order")
            .IsRequired();

        builder.HasOne(c => c.Place)
            .WithMany(p => p.ArFocusCues)
            .HasForeignKey(c => c.PlaceId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasOne(c => c.TargetPlace)
            .WithMany()
            .HasForeignKey(c => c.TargetPlaceId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasIndex(c => new { c.PlaceId, c.StartSeconds });
        builder.HasIndex(c => new { c.PlaceId, c.SortOrder });
    }
}
