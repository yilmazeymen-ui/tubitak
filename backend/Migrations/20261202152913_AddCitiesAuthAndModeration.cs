using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

#pragma warning disable CA1814 // Prefer jagged arrays over multidimensional

namespace backend.Migrations
{
    /// <inheritdoc />
    public partial class AddCitiesAuthAndModeration : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_historical_places_stop_number",
                table: "historical_places");

            migrationBuilder.AddColumn<int>(
                name: "city_id",
                table: "historical_places",
                type: "int",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<DateTime>(
                name: "created_at_utc",
                table: "historical_places",
                type: "datetime(6)",
                nullable: false,
                defaultValue: new DateTime(1, 1, 1, 0, 0, 0, 0, DateTimeKind.Unspecified));

            migrationBuilder.AddColumn<bool>(
                name: "is_anonymous",
                table: "historical_places",
                type: "tinyint(1)",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<string>(
                name: "rejection_reason",
                table: "historical_places",
                type: "varchar(1000)",
                maxLength: 1000,
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "reviewed_at_utc",
                table: "historical_places",
                type: "datetime(6)",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "reviewed_by_user_id",
                table: "historical_places",
                type: "char(36)",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "status",
                table: "historical_places",
                type: "varchar(32)",
                maxLength: 32,
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<Guid>(
                name: "submitted_by_user_id",
                table: "historical_places",
                type: "char(36)",
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "updated_at_utc",
                table: "historical_places",
                type: "datetime(6)",
                nullable: true);

            migrationBuilder.CreateTable(
                name: "cities",
                columns: table => new
                {
                    id = table.Column<int>(type: "int", nullable: false),
                    name = table.Column<string>(type: "varchar(100)", maxLength: 100, nullable: false),
                    slug = table.Column<string>(type: "varchar(100)", maxLength: 100, nullable: false),
                    latitude = table.Column<double>(type: "double", nullable: false),
                    longitude = table.Column<double>(type: "double", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_cities", x => x.id);
                })
                .Annotation("MySQL:Charset", "utf8mb4");

            migrationBuilder.CreateTable(
                name: "users",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "char(36)", nullable: false),
                    email = table.Column<string>(type: "varchar(256)", maxLength: 256, nullable: false),
                    display_name = table.Column<string>(type: "varchar(100)", maxLength: 100, nullable: false),
                    password_hash = table.Column<string>(type: "varchar(500)", maxLength: 500, nullable: false),
                    role = table.Column<string>(type: "varchar(32)", maxLength: 32, nullable: false),
                    is_active = table.Column<bool>(type: "tinyint(1)", nullable: false),
                    created_at_utc = table.Column<DateTime>(type: "datetime(6)", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_users", x => x.id);
                })
                .Annotation("MySQL:Charset", "utf8mb4");

            migrationBuilder.InsertData(
                table: "cities",
                columns: new[] { "id", "latitude", "longitude", "name", "slug" },
                values: new object[,]
                {
                    { 1, 37.0, 35.321300000000001, "Adana", "adana" },
                    { 2, 37.764800000000001, 38.278599999999997, "Adıyaman", "adiyaman" },
                    { 3, 38.750700000000002, 30.556699999999999, "Afyonkarahisar", "afyonkarahisar" },
                    { 4, 39.719099999999997, 43.0503, "Ağrı", "agri" },
                    { 5, 40.649900000000002, 35.835299999999997, "Amasya", "amasya" },
                    { 6, 39.933399999999999, 32.859699999999997, "Ankara", "ankara" },
                    { 7, 36.896900000000002, 30.7133, "Antalya", "antalya" },
                    { 8, 41.1828, 41.818300000000001, "Artvin", "artvin" },
                    { 9, 37.856000000000002, 27.8416, "Aydın", "aydin" },
                    { 10, 39.648400000000002, 27.8826, "Balıkesir", "balikesir" },
                    { 11, 40.145099999999999, 29.979900000000001, "Bilecik", "bilecik" },
                    { 12, 38.8855, 40.496600000000001, "Bingöl", "bingol" },
                    { 13, 38.400599999999997, 42.109499999999997, "Bitlis", "bitlis" },
                    { 14, 40.734999999999999, 31.606100000000001, "Bolu", "bolu" },
                    { 15, 37.720399999999998, 30.290800000000001, "Burdur", "burdur" },
                    { 16, 40.188499999999998, 29.061, "Bursa", "bursa" },
                    { 17, 40.1494, 26.403600000000001, "Çanakkale", "canakkale" },
                    { 18, 40.601300000000002, 33.613399999999999, "Çankırı", "cankiri" },
                    { 19, 40.550600000000003, 34.955599999999997, "Çorum", "corum" },
                    { 20, 37.776499999999999, 29.086400000000001, "Denizli", "denizli" },
                    { 21, 37.914400000000001, 40.230600000000003, "Diyarbakır", "diyarbakir" },
                    { 22, 41.681800000000003, 26.5623, "Edirne", "edirne" },
                    { 23, 38.680999999999997, 39.226399999999998, "Elazığ", "elazig" },
                    { 24, 39.75, 39.5, "Erzincan", "erzincan" },
                    { 25, 39.904299999999999, 41.267899999999997, "Erzurum", "erzurum" },
                    { 26, 39.776699999999998, 30.520600000000002, "Eskişehir", "eskisehir" },
                    { 27, 37.066200000000002, 37.383299999999998, "Gaziantep", "gaziantep" },
                    { 28, 40.912799999999997, 38.389499999999998, "Giresun", "giresun" },
                    { 29, 40.460299999999997, 39.481400000000001, "Gümüşhane", "gumushane" },
                    { 30, 37.583300000000001, 43.7333, "Hakkari", "hakkari" },
                    { 31, 36.202800000000003, 36.160400000000003, "Hatay", "hatay" },
                    { 32, 37.764800000000001, 30.5566, "Isparta", "isparta" },
                    { 33, 36.799999999999997, 34.633299999999998, "Mersin", "mersin" },
                    { 34, 41.008200000000002, 28.978400000000001, "İstanbul", "istanbul" },
                    { 35, 38.423699999999997, 27.142800000000001, "İzmir", "izmir" },
                    { 36, 40.601300000000002, 43.097499999999997, "Kars", "kars" },
                    { 37, 41.3887, 33.782699999999998, "Kastamonu", "kastamonu" },
                    { 38, 38.731200000000001, 35.478700000000003, "Kayseri", "kayseri" },
                    { 39, 41.7333, 27.216699999999999, "Kırklareli", "kirklareli" },
                    { 40, 39.142499999999998, 34.170900000000003, "Kırşehir", "kirsehir" },
                    { 41, 40.853299999999997, 29.881499999999999, "Kocaeli", "kocaeli" },
                    { 42, 37.874600000000001, 32.493200000000002, "Konya", "konya" },
                    { 43, 39.416699999999999, 29.9833, "Kütahya", "kutahya" },
                    { 44, 38.355200000000004, 38.3095, "Malatya", "malatya" },
                    { 45, 38.619100000000003, 27.428899999999999, "Manisa", "manisa" },
                    { 46, 37.585799999999999, 36.937100000000001, "Kahramanmaraş", "kahramanmaras" },
                    { 47, 37.321199999999997, 40.724499999999999, "Mardin", "mardin" },
                    { 48, 37.215299999999999, 28.363600000000002, "Muğla", "mugla" },
                    { 49, 38.743200000000002, 41.506399999999999, "Muş", "mus" },
                    { 50, 38.624400000000001, 34.7239, "Nevşehir", "nevsehir" },
                    { 51, 37.966700000000003, 34.683300000000003, "Niğde", "nigde" },
                    { 52, 40.983899999999998, 37.876399999999997, "Ordu", "ordu" },
                    { 53, 41.020099999999999, 40.523400000000002, "Rize", "rize" },
                    { 54, 40.756900000000002, 30.378299999999999, "Sakarya", "sakarya" },
                    { 55, 41.286700000000003, 36.329999999999998, "Samsun", "samsun" },
                    { 56, 37.933300000000003, 41.950000000000003, "Siirt", "siirt" },
                    { 57, 42.023099999999999, 35.153100000000002, "Sinop", "sinop" },
                    { 58, 39.747700000000002, 37.017899999999997, "Sivas", "sivas" },
                    { 59, 40.9833, 27.5167, "Tekirdağ", "tekirdag" },
                    { 60, 40.316699999999997, 36.549999999999997, "Tokat", "tokat" },
                    { 61, 41.002699999999997, 39.716799999999999, "Trabzon", "trabzon" },
                    { 62, 39.107900000000001, 39.540100000000002, "Tunceli", "tunceli" },
                    { 63, 37.167400000000001, 38.795499999999997, "Şanlıurfa", "sanliurfa" },
                    { 64, 38.682299999999998, 29.408200000000001, "Uşak", "usak" },
                    { 65, 38.489100000000001, 43.408900000000003, "Van", "van" },
                    { 66, 39.818100000000001, 34.814700000000002, "Yozgat", "yozgat" },
                    { 67, 41.456400000000002, 31.7987, "Zonguldak", "zonguldak" },
                    { 68, 38.368699999999997, 34.036999999999999, "Aksaray", "aksaray" },
                    { 69, 40.255200000000002, 40.224899999999998, "Bayburt", "bayburt" },
                    { 70, 37.175899999999999, 33.228700000000003, "Karaman", "karaman" },
                    { 71, 39.846800000000002, 33.515300000000003, "Kırıkkale", "kirikkale" },
                    { 72, 37.8812, 41.135100000000001, "Batman", "batman" },
                    { 73, 37.516399999999997, 42.461100000000002, "Şırnak", "sirnak" },
                    { 74, 41.634399999999999, 32.337499999999999, "Bartın", "bartin" },
                    { 75, 41.110500000000002, 42.702199999999998, "Ardahan", "ardahan" },
                    { 76, 39.916699999999999, 44.033299999999997, "Iğdır", "igdir" },
                    { 77, 40.649999999999999, 29.2667, "Yalova", "yalova" },
                    { 78, 41.206099999999999, 32.620399999999997, "Karabük", "karabuk" },
                    { 79, 36.718400000000003, 37.121200000000002, "Kilis", "kilis" },
                    { 80, 37.074199999999998, 36.247799999999998, "Osmaniye", "osmaniye" },
                    { 81, 40.843800000000002, 31.156500000000001, "Düzce", "duzce" }
                });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "aynali_carsi",
                columns: new[] { "city_id", "created_at_utc", "is_anonymous", "rejection_reason", "reviewed_at_utc", "reviewed_by_user_id", "status", "submitted_by_user_id", "updated_at_utc" },
                values: new object[] { 17, new DateTime(2026, 1, 1, 0, 0, 0, 0, DateTimeKind.Utc), false, null, null, null, "Approved", null, null });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "cimenlik_kalesi",
                columns: new[] { "city_id", "created_at_utc", "is_anonymous", "rejection_reason", "reviewed_at_utc", "reviewed_by_user_id", "status", "submitted_by_user_id", "updated_at_utc" },
                values: new object[] { 17, new DateTime(2026, 1, 1, 0, 0, 0, 0, DateTimeKind.Utc), false, null, null, null, "Approved", null, null });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "saat_kulesi",
                columns: new[] { "city_id", "created_at_utc", "is_anonymous", "rejection_reason", "reviewed_at_utc", "reviewed_by_user_id", "status", "submitted_by_user_id", "updated_at_utc" },
                values: new object[] { 17, new DateTime(2026, 1, 1, 0, 0, 0, 0, DateTimeKind.Utc), false, null, null, null, "Approved", null, null });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "truva_ati",
                columns: new[] { "city_id", "created_at_utc", "is_anonymous", "rejection_reason", "reviewed_at_utc", "reviewed_by_user_id", "status", "submitted_by_user_id", "updated_at_utc" },
                values: new object[] { 17, new DateTime(2026, 1, 1, 0, 0, 0, 0, DateTimeKind.Utc), false, null, null, null, "Approved", null, null });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "yali_camii",
                columns: new[] { "city_id", "created_at_utc", "is_anonymous", "rejection_reason", "reviewed_at_utc", "reviewed_by_user_id", "status", "submitted_by_user_id", "updated_at_utc" },
                values: new object[] { 17, new DateTime(2026, 1, 1, 0, 0, 0, 0, DateTimeKind.Utc), false, null, null, null, "Approved", null, null });

            migrationBuilder.CreateIndex(
                name: "IX_historical_places_city_id_status",
                table: "historical_places",
                columns: new[] { "city_id", "status" });

            migrationBuilder.CreateIndex(
                name: "IX_historical_places_reviewed_by_user_id",
                table: "historical_places",
                column: "reviewed_by_user_id");

            migrationBuilder.CreateIndex(
                name: "IX_historical_places_status_created_at_utc",
                table: "historical_places",
                columns: new[] { "status", "created_at_utc" });

            migrationBuilder.CreateIndex(
                name: "IX_historical_places_submitted_by_user_id",
                table: "historical_places",
                column: "submitted_by_user_id");

            migrationBuilder.CreateIndex(
                name: "IX_cities_slug",
                table: "cities",
                column: "slug",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_users_email",
                table: "users",
                column: "email",
                unique: true);

            migrationBuilder.AddForeignKey(
                name: "FK_historical_places_cities_city_id",
                table: "historical_places",
                column: "city_id",
                principalTable: "cities",
                principalColumn: "id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_historical_places_users_reviewed_by_user_id",
                table: "historical_places",
                column: "reviewed_by_user_id",
                principalTable: "users",
                principalColumn: "id",
                onDelete: ReferentialAction.SetNull);

            migrationBuilder.AddForeignKey(
                name: "FK_historical_places_users_submitted_by_user_id",
                table: "historical_places",
                column: "submitted_by_user_id",
                principalTable: "users",
                principalColumn: "id",
                onDelete: ReferentialAction.SetNull);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_historical_places_cities_city_id",
                table: "historical_places");

            migrationBuilder.DropForeignKey(
                name: "FK_historical_places_users_reviewed_by_user_id",
                table: "historical_places");

            migrationBuilder.DropForeignKey(
                name: "FK_historical_places_users_submitted_by_user_id",
                table: "historical_places");

            migrationBuilder.DropTable(
                name: "cities");

            migrationBuilder.DropTable(
                name: "users");

            migrationBuilder.DropIndex(
                name: "IX_historical_places_city_id_status",
                table: "historical_places");

            migrationBuilder.DropIndex(
                name: "IX_historical_places_reviewed_by_user_id",
                table: "historical_places");

            migrationBuilder.DropIndex(
                name: "IX_historical_places_status_created_at_utc",
                table: "historical_places");

            migrationBuilder.DropIndex(
                name: "IX_historical_places_submitted_by_user_id",
                table: "historical_places");

            migrationBuilder.DropColumn(
                name: "city_id",
                table: "historical_places");

            migrationBuilder.DropColumn(
                name: "created_at_utc",
                table: "historical_places");

            migrationBuilder.DropColumn(
                name: "is_anonymous",
                table: "historical_places");

            migrationBuilder.DropColumn(
                name: "rejection_reason",
                table: "historical_places");

            migrationBuilder.DropColumn(
                name: "reviewed_at_utc",
                table: "historical_places");

            migrationBuilder.DropColumn(
                name: "reviewed_by_user_id",
                table: "historical_places");

            migrationBuilder.DropColumn(
                name: "status",
                table: "historical_places");

            migrationBuilder.DropColumn(
                name: "submitted_by_user_id",
                table: "historical_places");

            migrationBuilder.DropColumn(
                name: "updated_at_utc",
                table: "historical_places");

            migrationBuilder.CreateIndex(
                name: "IX_historical_places_stop_number",
                table: "historical_places",
                column: "stop_number",
                unique: true);
        }
    }
}
