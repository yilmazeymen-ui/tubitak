using Microsoft.EntityFrameworkCore.Migrations;
using MySql.EntityFrameworkCore.Metadata;

#nullable disable

#pragma warning disable CA1814 // Prefer jagged arrays over multidimensional

namespace backend.Migrations
{
    /// <inheritdoc />
    public partial class InitialHistoricalPlaces : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AlterDatabase()
                .Annotation("MySQL:Charset", "utf8mb4");

            migrationBuilder.CreateTable(
                name: "historical_places",
                columns: table => new
                {
                    id = table.Column<string>(type: "varchar(64)", maxLength: 64, nullable: false),
                    stop_number = table.Column<int>(type: "int", nullable: false),
                    name = table.Column<string>(type: "varchar(200)", maxLength: 200, nullable: false),
                    subtitle = table.Column<string>(type: "varchar(300)", maxLength: 300, nullable: false),
                    category = table.Column<string>(type: "varchar(50)", maxLength: 50, nullable: false),
                    era = table.Column<string>(type: "varchar(50)", maxLength: 50, nullable: false),
                    year_label = table.Column<string>(type: "varchar(100)", maxLength: 100, nullable: false),
                    latitude = table.Column<double>(type: "double", nullable: false),
                    longitude = table.Column<double>(type: "double", nullable: false),
                    symbol_type = table.Column<string>(type: "varchar(50)", maxLength: 50, nullable: false),
                    image_folder = table.Column<string>(type: "varchar(255)", maxLength: 255, nullable: false),
                    summary = table.Column<string>(type: "text", nullable: false),
                    history = table.Column<string>(type: "text", nullable: false),
                    cultural_note = table.Column<string>(type: "text", nullable: false),
                    address = table.Column<string>(type: "varchar(500)", maxLength: 500, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_historical_places", x => x.id);
                })
                .Annotation("MySQL:Charset", "utf8mb4");

            migrationBuilder.CreateTable(
                name: "place_photos",
                columns: table => new
                {
                    id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("MySQL:ValueGenerationStrategy", MySQLValueGenerationStrategy.IdentityColumn),
                    place_id = table.Column<string>(type: "varchar(64)", maxLength: 64, nullable: false),
                    asset_path = table.Column<string>(type: "varchar(500)", maxLength: 500, nullable: false),
                    caption = table.Column<string>(type: "varchar(500)", maxLength: 500, nullable: false),
                    sort_order = table.Column<int>(type: "int", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_place_photos", x => x.id);
                    table.ForeignKey(
                        name: "FK_place_photos_historical_places_place_id",
                        column: x => x.place_id,
                        principalTable: "historical_places",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                })
                .Annotation("MySQL:Charset", "utf8mb4");

            migrationBuilder.CreateTable(
                name: "place_sources",
                columns: table => new
                {
                    id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("MySQL:ValueGenerationStrategy", MySQLValueGenerationStrategy.IdentityColumn),
                    place_id = table.Column<string>(type: "varchar(64)", maxLength: 64, nullable: false),
                    name = table.Column<string>(type: "varchar(500)", maxLength: 500, nullable: false),
                    sort_order = table.Column<int>(type: "int", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_place_sources", x => x.id);
                    table.ForeignKey(
                        name: "FK_place_sources_historical_places_place_id",
                        column: x => x.place_id,
                        principalTable: "historical_places",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                })
                .Annotation("MySQL:Charset", "utf8mb4");

            migrationBuilder.InsertData(
                table: "historical_places",
                columns: new[] { "id", "address", "category", "cultural_note", "era", "history", "image_folder", "latitude", "longitude", "name", "stop_number", "subtitle", "summary", "symbol_type", "year_label" },
                values: new object[,]
                {
                    { "aynali_carsi", "Kemalpaşa Mah., Çarşı Cd., Merkez / Çanakkale", "bazaar", "\"Çanakkale içinde aynalı çarşı\" dizeleriyle tüm Türkiye'nin bildiği yapı, günümüzde el sanatları ve yöresel ürün dükkânlarıyla canlı bir sosyal kültür mekânıdır.", "ottoman", "1890 yılında II. Abdülhamid döneminde Eliyo Hallio tarafından inşa ettirilmiştir. Gelibolu ve Çanakkale Savaşları sırasında hasar gören çarşı, sonraki dönemlerde restore edilerek yeniden kentin kültürel ve ticari yaşamına kazandırılmıştır.", "assets/images/aynali_carsi/", 40.146503000000003, 26.403804000000001, "Aynalı Çarşı", 4, "Tarihî Bedesten • Türkülerin Çarşısı", "Çanakkale Türküsü ile hafızalara kazınan, 1890 yılında yaptırılan ve kent ticaret kültürünü yaşatan tarihî kapalı çarşı.", "bazaar", "1890" },
                    { "cimenlik_kalesi", "Fevzipaşa Mah., Çanakkale Deniz Müzesi Komutanlığı, Merkez / Çanakkale", "castle", "Kale bahçesinde yer alan tarihî toplar ve Nusret Mayın Gemisi'nin birebir maketi, ziyaretçilere Çanakkale deniz tarihini yerinde deneyimleme olanağı sunar.", "ottoman", "Boğaz'ın en dar noktalarından birinde, karşı yakadaki Kilitbahir Kalesi ile birlikte inşa edilen Çimenlik Kalesi (Kale-i Sultaniye), hem Osmanlı döneminde hem de 1915 Çanakkale Deniz Savaşları'nda stratejik savunma görevi üstlenmiştir.", "assets/images/cimenlik_kalesi/", 40.146389999999997, 26.399170000000002, "Çimenlik Kalesi", 5, "Kale-i Sultaniye • Boğaz Savunma Kalesi", "Fatih Sultan Mehmet tarafından Çanakkale Boğazı'nın güvenliği için 1462 yılında yaptırılan, bugün Deniz Müzesi'ne ev sahipliği yapan görkemli kale.", "castle", "1462" },
                    { "saat_kulesi", "Kemalpaşa Mah., Saat Kulesi Meydanı, Merkez / Çanakkale", "clockTower", "Feribot iskelesine yalnızca birkaç adım mesafede yer alan Saat Kulesi, yüzyılı aşkın süredir Çanakkalelilerin günlük yaşamında yön ve buluşma noktası olmayı sürdürmektedir.", "ottoman", "1897 yılında İtalyan konsoloslarından Emili Vitalis'in vasiyetiyle bıraktığı bağışla inşa edilmiştir. Beş katlı, kare planlı kule yukarı doğru daralan zarif bir silüete sahiptir; zemin katında dönemin kent kültürünü yansıtan bir çeşme yer alır.", "assets/images/saat_kulesi/", 40.149611999999998, 26.402049000000002, "Çanakkale Saat Kulesi", 2, "İskele Meydanı • Osmanlı Kent Anıtı", "II. Abdülhamid döneminde inşa edilen, dört yöne bakan saat kadranları ve kesme Ayvalık taşı mimarisiyle Çanakkale'nin tarihî odak noktası.", "clockTower", "1897" },
                    { "truva_ati", "Cevat Paşa Mah., Kayserili Ahmet Paşa Cd. (Kordon Boyu), Merkez / Çanakkale", "monument", "Kordon yürüyüşünün buluşma noktası olan Truva Atı, hem antik dönem efsanelerini hem de modern kent kültürünü bir araya getirir. Hemen yanında Troya Ören Yeri'nin kabartmalı bir maketi de bulunur.", "antiquity", "2004 yılında çekilen \"Troy\" filmi için hazırlanan bu anıtsal maket, çekimlerin ardından Çanakkale'ye hediye edilerek Kordon Boyu'na yerleştirildi. Troya Antik Kenti'nin binlerce yıllık kültürel mirasını şehir merkezinde ziyaretçilerle buluşturur.", "assets/images/truva_ati/", 40.153399999999998, 26.4087, "Truva Atı", 1, "Kordon Boyu • Antik Miras Simgesi", "Homeros'un İlyada destanından ilham alan ve Çanakkale sahil şeridinin en tanınmış simgesi haline gelen dev tahta at heykeli.", "trojanHorse", "2004 (Film Yapımı)" },
                    { "yali_camii", "Kemalpaşa Mah., Çarşı Caddesi çevresi, Merkez / Çanakkale", "mosque", "Saat Kulesi, eski hanlar ve Aynalı Çarşı aksının tam üzerinde konumlanması, Osmanlı şehir planlamasında cami-çarşı-meydan ilişkisinin güzel bir örneğini sunar.", "ottoman", "19. yüzyıl ortalarında inşa edilen Yalı Camii, Çanakkale merkezinin geleneksel mahalle ve ticaret hayatıyla bütünleşmiş önemli yapılarından biridir. Zaman içinde geçirdiği onarımlarla özgün dokusunu koruyarak günümüze ulaşmıştır.", "assets/images/yali_camii/", 40.148960000000002, 26.402380000000001, "Yalı Camii", 3, "Tarihî Merkez • Osmanlı Camii Mimarisi", "Çanakkale'nin tarihî çarşı dokusu içinde, Saat Kulesi'ne komşu konumda yer alan 19. yüzyıl Osmanlı ibadethanesi.", "mosque", "1854" }
                });

            migrationBuilder.InsertData(
                table: "place_photos",
                columns: new[] { "id", "asset_path", "caption", "place_id", "sort_order" },
                values: new object[,]
                {
                    { 1, "assets/images/truva_ati/1.jpg", "Çanakkale Kordon Boyu'ndaki Truva Atı görünümü", "truva_ati", 1 },
                    { 2, "assets/images/truva_ati/2.jpg", "Boğaz manzarası eşliğinde Truva Atı detayı", "truva_ati", 2 },
                    { 3, "assets/images/saat_kulesi/1.jpg", "Çanakkale Saat Kulesi genel cephe görünümü", "saat_kulesi", 1 },
                    { 4, "assets/images/saat_kulesi/2.jpg", "Saat Kulesi çeşmesi ve taş işçiliği detayı", "saat_kulesi", 2 },
                    { 5, "assets/images/yali_camii/1.jpg", "Yalı Camii dış görünümü ve minaresi", "yali_camii", 1 },
                    { 6, "assets/images/yali_camii/2.jpg", "Cami avlusu ve mimari detayları", "yali_camii", 2 },
                    { 7, "assets/images/aynali_carsi/1.jpg", "Aynalı Çarşı tarihî giriş kapısı", "aynali_carsi", 1 },
                    { 8, "assets/images/aynali_carsi/2.jpg", "Çarşı içi kemerli koridor ve dükkânlar", "aynali_carsi", 2 },
                    { 9, "assets/images/cimenlik_kalesi/1.jpg", "Çimenlik Kalesi surları ve iç kale görünümü", "cimenlik_kalesi", 1 },
                    { 10, "assets/images/cimenlik_kalesi/2.jpg", "Deniz Müzesi bahçesi ve Nusret Mayın Gemisi maketi", "cimenlik_kalesi", 2 }
                });

            migrationBuilder.InsertData(
                table: "place_sources",
                columns: new[] { "id", "name", "place_id", "sort_order" },
                values: new object[,]
                {
                    { 1, "Çanakkale İl Kültür ve Turizm Müdürlüğü", "truva_ati", 1 },
                    { 2, "Troya Müzesi Arşiv Bilgileri", "truva_ati", 2 },
                    { 3, "TDV İslâm Ansiklopedisi — Osmanlı Saat Kuleleri", "saat_kulesi", 1 },
                    { 4, "Çanakkale Belediyesi Kent Rehberi", "saat_kulesi", 2 },
                    { 5, "Çanakkale Kültür Envanteri", "yali_camii", 1 },
                    { 6, "Vakıflar Genel Müdürlüğü Kayıtları", "yali_camii", 2 },
                    { 7, "Çanakkale İl Kültür ve Turizm Müdürlüğü", "aynali_carsi", 1 },
                    { 8, "Çanakkale Kent Müzesi ve Arşivi", "aynali_carsi", 2 },
                    { 9, "Çanakkale Deniz Müzesi Resmî Bilgileri", "cimenlik_kalesi", 1 },
                    { 10, "TDV İslâm Ansiklopedisi — Çanakkale Boğazı Kaleleri", "cimenlik_kalesi", 2 }
                });

            migrationBuilder.CreateIndex(
                name: "IX_historical_places_stop_number",
                table: "historical_places",
                column: "stop_number",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_place_photos_place_id_sort_order",
                table: "place_photos",
                columns: new[] { "place_id", "sort_order" });

            migrationBuilder.CreateIndex(
                name: "IX_place_sources_place_id_sort_order",
                table: "place_sources",
                columns: new[] { "place_id", "sort_order" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "place_photos");

            migrationBuilder.DropTable(
                name: "place_sources");

            migrationBuilder.DropTable(
                name: "historical_places");
        }
    }
}
