using backend.Models;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace backend.Data.Configurations;

public class PlaceSourceConfiguration : IEntityTypeConfiguration<PlaceSource>
{
    public void Configure(EntityTypeBuilder<PlaceSource> builder)
    {
        builder.ToTable("place_sources");

        builder.HasKey(s => s.Id);

        builder.Property(s => s.Id)
            .HasColumnName("id");

        builder.Property(s => s.PlaceId)
            .HasColumnName("place_id")
            .HasMaxLength(64)
            .IsRequired();

        builder.Property(s => s.Name)
            .HasColumnName("name")
            .HasMaxLength(500)
            .IsRequired();

        builder.Property(s => s.SortOrder)
            .HasColumnName("sort_order")
            .IsRequired();

        builder.HasOne(s => s.Place)
            .WithMany(place => place.Sources)
            .HasForeignKey(s => s.PlaceId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasIndex(s => new { s.PlaceId, s.SortOrder });

        builder.HasData(
            new PlaceSource
            {
                Id = 1,
                PlaceId = "truva_ati",
                Name = "Çanakkale İl Kültür ve Turizm Müdürlüğü",
                SortOrder = 1
            },
            new PlaceSource
            {
                Id = 2,
                PlaceId = "truva_ati",
                Name = "Troya Müzesi Arşiv Bilgileri",
                SortOrder = 2
            },
            new PlaceSource
            {
                Id = 3,
                PlaceId = "saat_kulesi",
                Name = "TDV İslâm Ansiklopedisi — Osmanlı Saat Kuleleri",
                SortOrder = 1
            },
            new PlaceSource
            {
                Id = 4,
                PlaceId = "saat_kulesi",
                Name = "Çanakkale Belediyesi Kent Rehberi",
                SortOrder = 2
            },
            new PlaceSource
            {
                Id = 5,
                PlaceId = "yali_camii",
                Name = "Çanakkale Kültür Envanteri",
                SortOrder = 1
            },
            new PlaceSource
            {
                Id = 6,
                PlaceId = "yali_camii",
                Name = "Vakıflar Genel Müdürlüğü Kayıtları",
                SortOrder = 2
            },
            new PlaceSource
            {
                Id = 7,
                PlaceId = "aynali_carsi",
                Name = "Çanakkale İl Kültür ve Turizm Müdürlüğü",
                SortOrder = 1
            },
            new PlaceSource
            {
                Id = 8,
                PlaceId = "aynali_carsi",
                Name = "Çanakkale Kent Müzesi ve Arşivi",
                SortOrder = 2
            },
            new PlaceSource
            {
                Id = 9,
                PlaceId = "cimenlik_kalesi",
                Name = "Çanakkale Deniz Müzesi Resmî Bilgileri",
                SortOrder = 1
            },
            new PlaceSource
            {
                Id = 10,
                PlaceId = "cimenlik_kalesi",
                Name = "TDV İslâm Ansiklopedisi — Çanakkale Boğazı Kaleleri",
                SortOrder = 2
            }
        );
    }
}
