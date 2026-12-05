using backend.Models;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace backend.Data.Configurations;

public class HistoricalPlaceConfiguration : IEntityTypeConfiguration<HistoricalPlace>
{
    public void Configure(EntityTypeBuilder<HistoricalPlace> builder)
    {
        builder.ToTable("historical_places");

        builder.HasKey(p => p.Id);

        builder.Property(p => p.Id)
            .HasColumnName("id")
            .HasMaxLength(64)
            .IsRequired();

        builder.Property(p => p.StopNumber)
            .HasColumnName("stop_number")
            .IsRequired();

        builder.Property(p => p.Name)
            .HasColumnName("name")
            .HasMaxLength(200)
            .IsRequired();

        builder.Property(p => p.Subtitle)
            .HasColumnName("subtitle")
            .HasMaxLength(300)
            .IsRequired();

        builder.Property(p => p.Category)
            .HasColumnName("category")
            .HasMaxLength(50)
            .IsRequired();

        builder.Property(p => p.Era)
            .HasColumnName("era")
            .HasMaxLength(50)
            .IsRequired();

        builder.Property(p => p.YearLabel)
            .HasColumnName("year_label")
            .HasMaxLength(100)
            .IsRequired();

        builder.Property(p => p.Latitude)
            .HasColumnName("latitude")
            .IsRequired();

        builder.Property(p => p.Longitude)
            .HasColumnName("longitude")
            .IsRequired();

        builder.Property(p => p.SymbolType)
            .HasColumnName("symbol_type")
            .HasMaxLength(50)
            .IsRequired();

        builder.Property(p => p.ImageFolder)
            .HasColumnName("image_folder")
            .HasMaxLength(255)
            .IsRequired();

        builder.Property(p => p.Summary)
            .HasColumnName("summary")
            .HasColumnType("text")
            .IsRequired();

        builder.Property(p => p.History)
            .HasColumnName("history")
            .HasColumnType("text")
            .IsRequired();

        builder.Property(p => p.CulturalNote)
            .HasColumnName("cultural_note")
            .HasColumnType("text")
            .IsRequired();

        builder.Property(p => p.Address)
            .HasColumnName("address")
            .HasMaxLength(500)
            .IsRequired();

        builder.Property(p => p.ArEnabled)
            .HasColumnName("ar_enabled")
            .HasDefaultValue(true)
            .IsRequired();

        builder.Property(p => p.ArTriggerRadiusMeters)
            .HasColumnName("ar_trigger_radius_meters")
            .HasDefaultValue(150)
            .IsRequired();

        builder.Property(p => p.ArHeightMeters)
            .HasColumnName("ar_height_meters")
            .HasDefaultValue(2.0)
            .IsRequired();

        builder.Property(p => p.ArShortGuide)
            .HasColumnName("ar_short_guide")
            .HasMaxLength(600);

        builder.Property(p => p.ArAudioTrackId)
            .HasColumnName("ar_audio_track_id");

        builder.Property(p => p.ArAudioAutoPlay)
            .HasColumnName("ar_audio_auto_play")
            .HasDefaultValue(true)
            .IsRequired();

        builder.Property(p => p.CityId)
            .HasColumnName("city_id")
            .IsRequired();

        builder.Property(p => p.Status)
            .HasColumnName("status")
            .HasConversion<string>()
            .HasMaxLength(32)
            .IsRequired();

        builder.Property(p => p.IsAnonymous)
            .HasColumnName("is_anonymous")
            .IsRequired();

        builder.Property(p => p.SubmittedByUserId)
            .HasColumnName("submitted_by_user_id");

        builder.Property(p => p.SubmittedByDisplayName)
            .HasColumnName("submitted_by_display_name")
            .HasMaxLength(100);

        builder.Property(p => p.SubmittedByEmail)
            .HasColumnName("submitted_by_email")
            .HasMaxLength(256);

        builder.Property(p => p.ReviewedByUserId)
            .HasColumnName("reviewed_by_user_id");

        builder.Property(p => p.ReviewedByDisplayName)
            .HasColumnName("reviewed_by_display_name")
            .HasMaxLength(100);

        builder.Property(p => p.CreatedAtUtc)
            .HasColumnName("created_at_utc")
            .IsRequired();

        builder.Property(p => p.UpdatedAtUtc)
            .HasColumnName("updated_at_utc");

        builder.Property(p => p.ReviewedAtUtc)
            .HasColumnName("reviewed_at_utc");

        builder.Property(p => p.RejectionReason)
            .HasColumnName("rejection_reason")
            .HasMaxLength(1000);

        builder.HasOne(p => p.City)
            .WithMany(c => c.Places)
            .HasForeignKey(p => p.CityId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne(p => p.SubmittedByUser)
            .WithMany(u => u.SubmittedPlaces)
            .HasForeignKey(p => p.SubmittedByUserId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasOne(p => p.ReviewedByUser)
            .WithMany(u => u.ReviewedPlaces)
            .HasForeignKey(p => p.ReviewedByUserId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasOne(p => p.ArAudioTrack)
            .WithMany(t => t.Places)
            .HasForeignKey(p => p.ArAudioTrackId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasIndex(p => new { p.CityId, p.Status });
        builder.HasIndex(p => new { p.Status, p.CreatedAtUtc });

        var seedCreatedAt = new DateTime(2026, 1, 1, 0, 0, 0, DateTimeKind.Utc);

        builder.HasData(
            new HistoricalPlace
            {
                Id = "truva_ati",
                CityId = 17,
                Status = ModerationStatus.Approved,
                IsAnonymous = false,
                CreatedAtUtc = seedCreatedAt,
                StopNumber = 1,
                Name = "Truva Atı",
                Subtitle = "Kordon Boyu • Antik Miras Simgesi",
                Category = "monument",
                Era = "antiquity",
                YearLabel = "2004 (Film Yapımı)",
                Latitude = 40.153400,
                Longitude = 26.408700,
                SymbolType = "trojanHorse",
                ImageFolder = "assets/images/truva_ati/",
                Summary = "Homeros'un İlyada destanından ilham alan ve Çanakkale sahil şeridinin en tanınmış simgesi haline gelen dev tahta at heykeli.",
                History = "2004 yılında çekilen \"Troy\" filmi için hazırlanan bu anıtsal maket, çekimlerin ardından Çanakkale'ye hediye edilerek Kordon Boyu'na yerleştirildi. Troya Antik Kenti'nin binlerce yıllık kültürel mirasını şehir merkezinde ziyaretçilerle buluşturur.",
                CulturalNote = "Kordon yürüyüşünün buluşma noktası olan Truva Atı, hem antik dönem efsanelerini hem de modern kent kültürünü bir araya getirir. Hemen yanında Troya Ören Yeri'nin kabartmalı bir maketi de bulunur.",
                Address = "Cevat Paşa Mah., Kayserili Ahmet Paşa Cd. (Kordon Boyu), Merkez / Çanakkale",
                ArEnabled = true,
                ArTriggerRadiusMeters = 150,
                ArHeightMeters = 8.0,
                ArShortGuide = "Kamerayı Kordon'daki dev tahta ata çevirin: 2004 yapımı Troy filminden Çanakkale'ye armağan edilen bu simge, 5.000 yıllık Troya mirasını sahile taşır."
            },
            new HistoricalPlace
            {
                Id = "saat_kulesi",
                CityId = 17,
                Status = ModerationStatus.Approved,
                IsAnonymous = false,
                CreatedAtUtc = seedCreatedAt,
                StopNumber = 2,
                Name = "Çanakkale Saat Kulesi",
                Subtitle = "İskele Meydanı • Osmanlı Kent Anıtı",
                Category = "clockTower",
                Era = "ottoman",
                YearLabel = "1897",
                Latitude = 40.149612,
                Longitude = 26.402049,
                SymbolType = "clockTower",
                ImageFolder = "assets/images/saat_kulesi/",
                Summary = "II. Abdülhamid döneminde inşa edilen, dört yöne bakan saat kadranları ve kesme Ayvalık taşı mimarisiyle Çanakkale'nin tarihî odak noktası.",
                History = "1897 yılında İtalyan konsoloslarından Emili Vitalis'in vasiyetiyle bıraktığı bağışla inşa edilmiştir. Beş katlı, kare planlı kule yukarı doğru daralan zarif bir silüete sahiptir; zemin katında dönemin kent kültürünü yansıtan bir çeşme yer alır.",
                CulturalNote = "Feribot iskelesine yalnızca birkaç adım mesafede yer alan Saat Kulesi, yüzyılı aşkın süredir Çanakkalelilerin günlük yaşamında yön ve buluşma noktası olmayı sürdürmektedir.",
                Address = "Kemalpaşa Mah., Saat Kulesi Meydanı, Merkez / Çanakkale",
                ArEnabled = true,
                ArTriggerRadiusMeters = 150,
                ArHeightMeters = 12.0,
                ArShortGuide = "1897'den beri İskele Meydanı'na bakan beş katlı Saat Kulesi'ne odaklanın. Zaman Penceresi ile 19. yüzyıl sonu görünümünü canlı karşılaştırabilirsiniz."
            },
            new HistoricalPlace
            {
                Id = "yali_camii",
                CityId = 17,
                Status = ModerationStatus.Approved,
                IsAnonymous = false,
                CreatedAtUtc = seedCreatedAt,
                StopNumber = 3,
                Name = "Yalı Camii",
                Subtitle = "Tarihî Merkez • Osmanlı Camii Mimarisi",
                Category = "mosque",
                Era = "ottoman",
                YearLabel = "1854",
                Latitude = 40.148960,
                Longitude = 26.402380,
                SymbolType = "mosque",
                ImageFolder = "assets/images/yali_camii/",
                Summary = "Çanakkale'nin tarihî çarşı dokusu içinde, Saat Kulesi'ne komşu konumda yer alan 19. yüzyıl Osmanlı ibadethanesi.",
                History = "19. yüzyıl ortalarında inşa edilen Yalı Camii, Çanakkale merkezinin geleneksel mahalle ve ticaret hayatıyla bütünleşmiş önemli yapılarından biridir. Zaman içinde geçirdiği onarımlarla özgün dokusunu koruyarak günümüze ulaşmıştır.",
                CulturalNote = "Saat Kulesi, eski hanlar ve Aynalı Çarşı aksının tam üzerinde konumlanması, Osmanlı şehir planlamasında cami-çarşı-meydan ilişkisinin güzel bir örneğini sunar.",
                Address = "Kemalpaşa Mah., Çarşı Caddesi çevresi, Merkez / Çanakkale",
                ArEnabled = true,
                ArTriggerRadiusMeters = 120,
                ArHeightMeters = 10.0,
                ArShortGuide = "1854 tarihli Yalı Camii, Osmanlı kent planlamasında cami-çarşı-meydan ekseninin tam merkezinde yer alır."
            },
            new HistoricalPlace
            {
                Id = "aynali_carsi",
                CityId = 17,
                Status = ModerationStatus.Approved,
                IsAnonymous = false,
                CreatedAtUtc = seedCreatedAt,
                StopNumber = 4,
                Name = "Aynalı Çarşı",
                Subtitle = "Tarihî Bedesten • Türkülerin Çarşısı",
                Category = "bazaar",
                Era = "ottoman",
                YearLabel = "1890",
                Latitude = 40.146503,
                Longitude = 26.403804,
                SymbolType = "bazaar",
                ImageFolder = "assets/images/aynali_carsi/",
                Summary = "Çanakkale Türküsü ile hafızalara kazınan, 1890 yılında yaptırılan ve kent ticaret kültürünü yaşatan tarihî kapalı çarşı.",
                History = "1890 yılında II. Abdülhamid döneminde Eliyo Hallio tarafından inşa ettirilmiştir. Gelibolu ve Çanakkale Savaşları sırasında hasar gören çarşı, sonraki dönemlerde restore edilerek yeniden kentin kültürel ve ticari yaşamına kazandırılmıştır.",
                CulturalNote = "\"Çanakkale içinde aynalı çarşı\" dizeleriyle tüm Türkiye'nin bildiği yapı, günümüzde el sanatları ve yöresel ürün dükkânlarıyla canlı bir sosyal kültür mekânıdır.",
                Address = "Kemalpaşa Mah., Çarşı Cd., Merkez / Çanakkale",
                ArEnabled = true,
                ArTriggerRadiusMeters = 120,
                ArHeightMeters = 5.0,
                ArShortGuide = "Çanakkale Türküsü'ne ilham veren 1890 yapımı Aynalı Çarşı girişindesiniz. Zaman Penceresi ile tarihî bedesten dokusunu inceleyin."
            },
            new HistoricalPlace
            {
                Id = "cimenlik_kalesi",
                CityId = 17,
                Status = ModerationStatus.Approved,
                IsAnonymous = false,
                CreatedAtUtc = seedCreatedAt,
                StopNumber = 5,
                Name = "Çimenlik Kalesi",
                Subtitle = "Kale-i Sultaniye • Boğaz Savunma Kalesi",
                Category = "castle",
                Era = "ottoman",
                YearLabel = "1462",
                Latitude = 40.146390,
                Longitude = 26.399170,
                SymbolType = "castle",
                ImageFolder = "assets/images/cimenlik_kalesi/",
                Summary = "Fatih Sultan Mehmet tarafından Çanakkale Boğazı'nın güvenliği için 1462 yılında yaptırılan, bugün Deniz Müzesi'ne ev sahipliği yapan görkemli kale.",
                History = "Boğaz'ın en dar noktalarından birinde, karşı yakadaki Kilitbahir Kalesi ile birlikte inşa edilen Çimenlik Kalesi (Kale-i Sultaniye), hem Osmanlı döneminde hem de 1915 Çanakkale Deniz Savaşları'nda stratejik savunma görevi üstlenmiştir.",
                CulturalNote = "Kale bahçesinde yer alan tarihî toplar ve Nusret Mayın Gemisi'nin birebir maketi, ziyaretçilere Çanakkale deniz tarihini yerinde deneyimleme olanağı sunar.",
                Address = "Fevzipaşa Mah., Çanakkale Deniz Müzesi Komutanlığı, Merkez / Çanakkale",
                ArEnabled = true,
                ArTriggerRadiusMeters = 180,
                ArHeightMeters = 9.0,
                ArShortGuide = "1462'de Fatih Sultan Mehmet'in yaptırdığı Kale-i Sultaniye'nin surlarına bakıyorsunuz; 1915 Boğaz savunmasının kilit noktasıdır."
            }
        );
    }
}
