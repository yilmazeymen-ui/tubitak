using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace backend.Migrations
{
    /// <inheritdoc />
    public partial class AddPlaceArHeight : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<double>(
                name: "ar_height_meters",
                table: "historical_places",
                type: "double",
                nullable: false,
                defaultValue: 2.0);

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "aynali_carsi",
                column: "ar_height_meters",
                value: 5.0);

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "cimenlik_kalesi",
                column: "ar_height_meters",
                value: 9.0);

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "saat_kulesi",
                column: "ar_height_meters",
                value: 12.0);

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "truva_ati",
                column: "ar_height_meters",
                value: 8.0);

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "yali_camii",
                column: "ar_height_meters",
                value: 10.0);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "ar_height_meters",
                table: "historical_places");
        }
    }
}
