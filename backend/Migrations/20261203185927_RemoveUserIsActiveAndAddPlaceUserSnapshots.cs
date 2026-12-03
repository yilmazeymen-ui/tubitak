using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace backend.Migrations
{
    /// <inheritdoc />
    public partial class RemoveUserIsActiveAndAddPlaceUserSnapshots : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "reviewed_by_display_name",
                table: "historical_places",
                type: "varchar(100)",
                maxLength: 100,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "submitted_by_display_name",
                table: "historical_places",
                type: "varchar(100)",
                maxLength: 100,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "submitted_by_email",
                table: "historical_places",
                type: "varchar(256)",
                maxLength: 256,
                nullable: true);

            migrationBuilder.Sql(@"
                UPDATE historical_places p
                INNER JOIN users u ON p.submitted_by_user_id = u.id
                SET p.submitted_by_display_name = u.display_name,
                    p.submitted_by_email = u.email;
            ");

            migrationBuilder.Sql(@"
                UPDATE historical_places p
                INNER JOIN users u ON p.reviewed_by_user_id = u.id
                SET p.reviewed_by_display_name = u.display_name;
            ");

            migrationBuilder.Sql("DELETE FROM users WHERE is_active = 0;");

            migrationBuilder.DropColumn(
                name: "is_active",
                table: "users");

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "aynali_carsi",
                columns: new[] { "reviewed_by_display_name", "submitted_by_display_name", "submitted_by_email" },
                values: new object[] { null, null, null });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "cimenlik_kalesi",
                columns: new[] { "reviewed_by_display_name", "submitted_by_display_name", "submitted_by_email" },
                values: new object[] { null, null, null });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "saat_kulesi",
                columns: new[] { "reviewed_by_display_name", "submitted_by_display_name", "submitted_by_email" },
                values: new object[] { null, null, null });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "truva_ati",
                columns: new[] { "reviewed_by_display_name", "submitted_by_display_name", "submitted_by_email" },
                values: new object[] { null, null, null });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "yali_camii",
                columns: new[] { "reviewed_by_display_name", "submitted_by_display_name", "submitted_by_email" },
                values: new object[] { null, null, null });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "reviewed_by_display_name",
                table: "historical_places");

            migrationBuilder.DropColumn(
                name: "submitted_by_display_name",
                table: "historical_places");

            migrationBuilder.DropColumn(
                name: "submitted_by_email",
                table: "historical_places");

            migrationBuilder.AddColumn<bool>(
                name: "is_active",
                table: "users",
                type: "tinyint(1)",
                nullable: false,
                defaultValue: false);
        }
    }
}
