using backend.Models;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace backend.Data.Configurations;

public class PlacePhotoConfiguration : IEntityTypeConfiguration<PlacePhoto>
{
    public void Configure(EntityTypeBuilder<PlacePhoto> builder)
    {
        builder.ToTable("place_photos");

        builder.HasKey(p => p.Id);

        builder.Property(p => p.Id)
            .HasColumnName("id");

        builder.Property(p => p.PlaceId)
            .HasColumnName("place_id")
            .HasMaxLength(64)
            .IsRequired();

        builder.Property(p => p.AssetPath)
            .HasColumnName("asset_path")
            .HasMaxLength(500)
            .IsRequired();

        builder.Property(p => p.Caption)
            .HasColumnName("caption")
            .HasMaxLength(500)
            .IsRequired();

        builder.Property(p => p.SortOrder)
            .HasColumnName("sort_order")
            .IsRequired();

        builder.HasOne(p => p.Place)
            .WithMany(place => place.Photos)
            .HasForeignKey(p => p.PlaceId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasIndex(p => new { p.PlaceId, p.SortOrder });

        builder.HasData(
            new PlacePhoto
            {
                Id = 1,
                PlaceId = "truva_ati",
                AssetPath = "assets/images/truva_ati/1.jpg",
                Caption = "Çanakkale Kordon Boyu'ndaki Truva Atı görünümü",
                SortOrder = 1
            },
            new PlacePhoto
            {
                Id = 2,
                PlaceId = "truva_ati",
                AssetPath = "assets/images/truva_ati/2.jpg",
                Caption = "Boğaz manzarası eşliğinde Truva Atı detayı",
                SortOrder = 2
            },
            new PlacePhoto
            {
                Id = 3,
                PlaceId = "saat_kulesi",
                AssetPath = "assets/images/saat_kulesi/1.jpg",
                Caption = "Çanakkale Saat Kulesi genel cephe görünümü",
                SortOrder = 1
            },
            new PlacePhoto
            {
                Id = 4,
                PlaceId = "saat_kulesi",
                AssetPath = "assets/images/saat_kulesi/2.jpg",
                Caption = "Saat Kulesi çeşmesi ve taş işçiliği detayı",
                SortOrder = 2
            },
            new PlacePhoto
            {
                Id = 5,
                PlaceId = "yali_camii",
                AssetPath = "assets/images/yali_camii/1.jpg",
                Caption = "Yalı Camii dış görünümü ve minaresi",
                SortOrder = 1
            },
            new PlacePhoto
            {
                Id = 6,
                PlaceId = "yali_camii",
                AssetPath = "assets/images/yali_camii/2.jpg",
                Caption = "Cami avlusu ve mimari detayları",
                SortOrder = 2
            },
            new PlacePhoto
            {
                Id = 7,
                PlaceId = "aynali_carsi",
                AssetPath = "assets/images/aynali_carsi/1.jpg",
                Caption = "Aynalı Çarşı tarihî giriş kapısı",
                SortOrder = 1
            },
            new PlacePhoto
            {
                Id = 8,
                PlaceId = "aynali_carsi",
                AssetPath = "assets/images/aynali_carsi/2.jpg",
                Caption = "Çarşı içi kemerli koridor ve dükkânlar",
                SortOrder = 2
            },
            new PlacePhoto
            {
                Id = 9,
                PlaceId = "cimenlik_kalesi",
                AssetPath = "assets/images/cimenlik_kalesi/1.jpg",
                Caption = "Çimenlik Kalesi surları ve iç kale görünümü",
                SortOrder = 1
            },
            new PlacePhoto
            {
                Id = 10,
                PlaceId = "cimenlik_kalesi",
                AssetPath = "assets/images/cimenlik_kalesi/2.jpg",
                Caption = "Deniz Müzesi bahçesi ve Nusret Mayın Gemisi maketi",
                SortOrder = 2
            }
        );
    }
}
