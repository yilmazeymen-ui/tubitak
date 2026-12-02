using backend.Models;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace backend.Data.Configurations;

public class CityConfiguration : IEntityTypeConfiguration<City>
{
    public void Configure(EntityTypeBuilder<City> builder)
    {
        builder.ToTable("cities");

        builder.HasKey(c => c.Id);

        builder.Property(c => c.Id)
            .HasColumnName("id")
            .ValueGeneratedNever();

        builder.Property(c => c.Name)
            .HasColumnName("name")
            .HasMaxLength(100)
            .IsRequired();

        builder.Property(c => c.Slug)
            .HasColumnName("slug")
            .HasMaxLength(100)
            .IsRequired();

        builder.HasIndex(c => c.Slug)
            .IsUnique();

        builder.Property(c => c.Latitude)
            .HasColumnName("latitude")
            .IsRequired();

        builder.Property(c => c.Longitude)
            .HasColumnName("longitude")
            .IsRequired();

        builder.HasData(
            new City { Id = 1, Name = "Adana", Slug = "adana", Latitude = 37.0000, Longitude = 35.3213 },
            new City { Id = 2, Name = "Adıyaman", Slug = "adiyaman", Latitude = 37.7648, Longitude = 38.2786 },
            new City { Id = 3, Name = "Afyonkarahisar", Slug = "afyonkarahisar", Latitude = 38.7507, Longitude = 30.5567 },
            new City { Id = 4, Name = "Ağrı", Slug = "agri", Latitude = 39.7191, Longitude = 43.0503 },
            new City { Id = 5, Name = "Amasya", Slug = "amasya", Latitude = 40.6499, Longitude = 35.8353 },
            new City { Id = 6, Name = "Ankara", Slug = "ankara", Latitude = 39.9334, Longitude = 32.8597 },
            new City { Id = 7, Name = "Antalya", Slug = "antalya", Latitude = 36.8969, Longitude = 30.7133 },
            new City { Id = 8, Name = "Artvin", Slug = "artvin", Latitude = 41.1828, Longitude = 41.8183 },
            new City { Id = 9, Name = "Aydın", Slug = "aydin", Latitude = 37.8560, Longitude = 27.8416 },
            new City { Id = 10, Name = "Balıkesir", Slug = "balikesir", Latitude = 39.6484, Longitude = 27.8826 },
            new City { Id = 11, Name = "Bilecik", Slug = "bilecik", Latitude = 40.1451, Longitude = 29.9799 },
            new City { Id = 12, Name = "Bingöl", Slug = "bingol", Latitude = 38.8855, Longitude = 40.4966 },
            new City { Id = 13, Name = "Bitlis", Slug = "bitlis", Latitude = 38.4006, Longitude = 42.1095 },
            new City { Id = 14, Name = "Bolu", Slug = "bolu", Latitude = 40.7350, Longitude = 31.6061 },
            new City { Id = 15, Name = "Burdur", Slug = "burdur", Latitude = 37.7204, Longitude = 30.2908 },
            new City { Id = 16, Name = "Bursa", Slug = "bursa", Latitude = 40.1885, Longitude = 29.0610 },
            new City { Id = 17, Name = "Çanakkale", Slug = "canakkale", Latitude = 40.1494, Longitude = 26.4036 },
            new City { Id = 18, Name = "Çankırı", Slug = "cankiri", Latitude = 40.6013, Longitude = 33.6134 },
            new City { Id = 19, Name = "Çorum", Slug = "corum", Latitude = 40.5506, Longitude = 34.9556 },
            new City { Id = 20, Name = "Denizli", Slug = "denizli", Latitude = 37.7765, Longitude = 29.0864 },
            new City { Id = 21, Name = "Diyarbakır", Slug = "diyarbakir", Latitude = 37.9144, Longitude = 40.2306 },
            new City { Id = 22, Name = "Edirne", Slug = "edirne", Latitude = 41.6818, Longitude = 26.5623 },
            new City { Id = 23, Name = "Elazığ", Slug = "elazig", Latitude = 38.6810, Longitude = 39.2264 },
            new City { Id = 24, Name = "Erzincan", Slug = "erzincan", Latitude = 39.7500, Longitude = 39.5000 },
            new City { Id = 25, Name = "Erzurum", Slug = "erzurum", Latitude = 39.9043, Longitude = 41.2679 },
            new City { Id = 26, Name = "Eskişehir", Slug = "eskisehir", Latitude = 39.7767, Longitude = 30.5206 },
            new City { Id = 27, Name = "Gaziantep", Slug = "gaziantep", Latitude = 37.0662, Longitude = 37.3833 },
            new City { Id = 28, Name = "Giresun", Slug = "giresun", Latitude = 40.9128, Longitude = 38.3895 },
            new City { Id = 29, Name = "Gümüşhane", Slug = "gumushane", Latitude = 40.4603, Longitude = 39.4814 },
            new City { Id = 30, Name = "Hakkari", Slug = "hakkari", Latitude = 37.5833, Longitude = 43.7333 },
            new City { Id = 31, Name = "Hatay", Slug = "hatay", Latitude = 36.2028, Longitude = 36.1604 },
            new City { Id = 32, Name = "Isparta", Slug = "isparta", Latitude = 37.7648, Longitude = 30.5566 },
            new City { Id = 33, Name = "Mersin", Slug = "mersin", Latitude = 36.8000, Longitude = 34.6333 },
            new City { Id = 34, Name = "İstanbul", Slug = "istanbul", Latitude = 41.0082, Longitude = 28.9784 },
            new City { Id = 35, Name = "İzmir", Slug = "izmir", Latitude = 38.4237, Longitude = 27.1428 },
            new City { Id = 36, Name = "Kars", Slug = "kars", Latitude = 40.6013, Longitude = 43.0975 },
            new City { Id = 37, Name = "Kastamonu", Slug = "kastamonu", Latitude = 41.3887, Longitude = 33.7827 },
            new City { Id = 38, Name = "Kayseri", Slug = "kayseri", Latitude = 38.7312, Longitude = 35.4787 },
            new City { Id = 39, Name = "Kırklareli", Slug = "kirklareli", Latitude = 41.7333, Longitude = 27.2167 },
            new City { Id = 40, Name = "Kırşehir", Slug = "kirsehir", Latitude = 39.1425, Longitude = 34.1709 },
            new City { Id = 41, Name = "Kocaeli", Slug = "kocaeli", Latitude = 40.8533, Longitude = 29.8815 },
            new City { Id = 42, Name = "Konya", Slug = "konya", Latitude = 37.8746, Longitude = 32.4932 },
            new City { Id = 43, Name = "Kütahya", Slug = "kutahya", Latitude = 39.4167, Longitude = 29.9833 },
            new City { Id = 44, Name = "Malatya", Slug = "malatya", Latitude = 38.3552, Longitude = 38.3095 },
            new City { Id = 45, Name = "Manisa", Slug = "manisa", Latitude = 38.6191, Longitude = 27.4289 },
            new City { Id = 46, Name = "Kahramanmaraş", Slug = "kahramanmaras", Latitude = 37.5858, Longitude = 36.9371 },
            new City { Id = 47, Name = "Mardin", Slug = "mardin", Latitude = 37.3212, Longitude = 40.7245 },
            new City { Id = 48, Name = "Muğla", Slug = "mugla", Latitude = 37.2153, Longitude = 28.3636 },
            new City { Id = 49, Name = "Muş", Slug = "mus", Latitude = 38.7432, Longitude = 41.5064 },
            new City { Id = 50, Name = "Nevşehir", Slug = "nevsehir", Latitude = 38.6244, Longitude = 34.7239 },
            new City { Id = 51, Name = "Niğde", Slug = "nigde", Latitude = 37.9667, Longitude = 34.6833 },
            new City { Id = 52, Name = "Ordu", Slug = "ordu", Latitude = 40.9839, Longitude = 37.8764 },
            new City { Id = 53, Name = "Rize", Slug = "rize", Latitude = 41.0201, Longitude = 40.5234 },
            new City { Id = 54, Name = "Sakarya", Slug = "sakarya", Latitude = 40.7569, Longitude = 30.3783 },
            new City { Id = 55, Name = "Samsun", Slug = "samsun", Latitude = 41.2867, Longitude = 36.3300 },
            new City { Id = 56, Name = "Siirt", Slug = "siirt", Latitude = 37.9333, Longitude = 41.9500 },
            new City { Id = 57, Name = "Sinop", Slug = "sinop", Latitude = 42.0231, Longitude = 35.1531 },
            new City { Id = 58, Name = "Sivas", Slug = "sivas", Latitude = 39.7477, Longitude = 37.0179 },
            new City { Id = 59, Name = "Tekirdağ", Slug = "tekirdag", Latitude = 40.9833, Longitude = 27.5167 },
            new City { Id = 60, Name = "Tokat", Slug = "tokat", Latitude = 40.3167, Longitude = 36.5500 },
            new City { Id = 61, Name = "Trabzon", Slug = "trabzon", Latitude = 41.0027, Longitude = 39.7168 },
            new City { Id = 62, Name = "Tunceli", Slug = "tunceli", Latitude = 39.1079, Longitude = 39.5401 },
            new City { Id = 63, Name = "Şanlıurfa", Slug = "sanliurfa", Latitude = 37.1674, Longitude = 38.7955 },
            new City { Id = 64, Name = "Uşak", Slug = "usak", Latitude = 38.6823, Longitude = 29.4082 },
            new City { Id = 65, Name = "Van", Slug = "van", Latitude = 38.4891, Longitude = 43.4089 },
            new City { Id = 66, Name = "Yozgat", Slug = "yozgat", Latitude = 39.8181, Longitude = 34.8147 },
            new City { Id = 67, Name = "Zonguldak", Slug = "zonguldak", Latitude = 41.4564, Longitude = 31.7987 },
            new City { Id = 68, Name = "Aksaray", Slug = "aksaray", Latitude = 38.3687, Longitude = 34.0370 },
            new City { Id = 69, Name = "Bayburt", Slug = "bayburt", Latitude = 40.2552, Longitude = 40.2249 },
            new City { Id = 70, Name = "Karaman", Slug = "karaman", Latitude = 37.1759, Longitude = 33.2287 },
            new City { Id = 71, Name = "Kırıkkale", Slug = "kirikkale", Latitude = 39.8468, Longitude = 33.5153 },
            new City { Id = 72, Name = "Batman", Slug = "batman", Latitude = 37.8812, Longitude = 41.1351 },
            new City { Id = 73, Name = "Şırnak", Slug = "sirnak", Latitude = 37.5164, Longitude = 42.4611 },
            new City { Id = 74, Name = "Bartın", Slug = "bartin", Latitude = 41.6344, Longitude = 32.3375 },
            new City { Id = 75, Name = "Ardahan", Slug = "ardahan", Latitude = 41.1105, Longitude = 42.7022 },
            new City { Id = 76, Name = "Iğdır", Slug = "igdir", Latitude = 39.9167, Longitude = 44.0333 },
            new City { Id = 77, Name = "Yalova", Slug = "yalova", Latitude = 40.6500, Longitude = 29.2667 },
            new City { Id = 78, Name = "Karabük", Slug = "karabuk", Latitude = 41.2061, Longitude = 32.6204 },
            new City { Id = 79, Name = "Kilis", Slug = "kilis", Latitude = 36.7184, Longitude = 37.1212 },
            new City { Id = 80, Name = "Osmaniye", Slug = "osmaniye", Latitude = 37.0742, Longitude = 36.2478 },
            new City { Id = 81, Name = "Düzce", Slug = "duzce", Latitude = 40.8438, Longitude = 31.1565 }
        );
    }
}
