using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace backend.Migrations
{
    /// <inheritdoc />
    public partial class AddPlaceArFields : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "ar_enabled",
                table: "historical_places",
                type: "tinyint(1)",
                nullable: false,
                defaultValue: true);

            migrationBuilder.AddColumn<string>(
                name: "ar_short_guide",
                table: "historical_places",
                type: "varchar(600)",
                maxLength: 600,
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "ar_trigger_radius_meters",
                table: "historical_places",
                type: "int",
                nullable: false,
                defaultValue: 150);

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "aynali_carsi",
                columns: new[] { "ar_enabled", "ar_short_guide", "ar_trigger_radius_meters" },
                values: new object[] { true, "Çanakkale Türküsü'ne ilham veren 1890 yapımı Aynalı Çarşı girişindesiniz. Zaman Penceresi ile tarihî bedesten dokusunu inceleyin.", 120 });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "cimenlik_kalesi",
                columns: new[] { "ar_enabled", "ar_short_guide", "ar_trigger_radius_meters" },
                values: new object[] { true, "1462'de Fatih Sultan Mehmet'in yaptırdığı Kale-i Sultaniye'nin surlarına bakıyorsunuz; 1915 Boğaz savunmasının kilit noktasıdır.", 180 });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "saat_kulesi",
                columns: new[] { "ar_enabled", "ar_short_guide", "ar_trigger_radius_meters" },
                values: new object[] { true, "1897'den beri İskele Meydanı'na bakan beş katlı Saat Kulesi'ne odaklanın. Zaman Penceresi ile 19. yüzyıl sonu görünümünü canlı karşılaştırabilirsiniz.", 150 });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "truva_ati",
                columns: new[] { "ar_enabled", "ar_short_guide", "ar_trigger_radius_meters" },
                values: new object[] { true, "Kamerayı Kordon'daki dev tahta ata çevirin: 2004 yapımı Troy filminden Çanakkale'ye armağan edilen bu simge, 5.000 yıllık Troya mirasını sahile taşır.", 150 });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "yali_camii",
                columns: new[] { "ar_enabled", "ar_short_guide", "ar_trigger_radius_meters" },
                values: new object[] { true, "1854 tarihli Yalı Camii, Osmanlı kent planlamasında cami-çarşı-meydan ekseninin tam merkezinde yer alır.", 120 });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "ar_enabled",
                table: "historical_places");

            migrationBuilder.DropColumn(
                name: "ar_short_guide",
                table: "historical_places");

            migrationBuilder.DropColumn(
                name: "ar_trigger_radius_meters",
                table: "historical_places");
        }
    }
}
