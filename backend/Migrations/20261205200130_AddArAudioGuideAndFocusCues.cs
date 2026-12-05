using System;
using Microsoft.EntityFrameworkCore.Migrations;
using MySql.EntityFrameworkCore.Metadata;

#nullable disable

namespace backend.Migrations
{
    /// <inheritdoc />
    public partial class AddArAudioGuideAndFocusCues : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "ar_audio_auto_play",
                table: "historical_places",
                type: "tinyint(1)",
                nullable: false,
                defaultValue: true);

            migrationBuilder.AddColumn<int>(
                name: "ar_audio_track_id",
                table: "historical_places",
                type: "int",
                nullable: true);

            migrationBuilder.CreateTable(
                name: "ar_audio_tracks",
                columns: table => new
                {
                    id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("MySQL:ValueGenerationStrategy", MySQLValueGenerationStrategy.IdentityColumn),
                    title = table.Column<string>(type: "varchar(200)", maxLength: 200, nullable: false),
                    description = table.Column<string>(type: "varchar(1000)", maxLength: 1000, nullable: true),
                    audio_url = table.Column<string>(type: "varchar(500)", maxLength: 500, nullable: false),
                    duration_seconds = table.Column<double>(type: "double", nullable: true),
                    file_size_bytes = table.Column<long>(type: "bigint", nullable: true),
                    content_type = table.Column<string>(type: "varchar(100)", maxLength: 100, nullable: true),
                    created_at_utc = table.Column<DateTime>(type: "datetime(6)", nullable: false),
                    updated_at_utc = table.Column<DateTime>(type: "datetime(6)", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_ar_audio_tracks", x => x.id);
                })
                .Annotation("MySQL:Charset", "utf8mb4");

            migrationBuilder.CreateTable(
                name: "ar_focus_cues",
                columns: table => new
                {
                    id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("MySQL:ValueGenerationStrategy", MySQLValueGenerationStrategy.IdentityColumn),
                    place_id = table.Column<string>(type: "varchar(64)", maxLength: 64, nullable: false),
                    start_seconds = table.Column<double>(type: "double", nullable: false),
                    end_seconds = table.Column<double>(type: "double", nullable: true),
                    title = table.Column<string>(type: "varchar(160)", maxLength: 160, nullable: false),
                    instruction_text = table.Column<string>(type: "varchar(400)", maxLength: 400, nullable: true),
                    target_type = table.Column<string>(type: "varchar(20)", maxLength: 20, nullable: false, defaultValue: "customPoint"),
                    target_place_id = table.Column<string>(type: "varchar(64)", maxLength: 64, nullable: true),
                    latitude = table.Column<double>(type: "double", nullable: true),
                    longitude = table.Column<double>(type: "double", nullable: true),
                    height_meters = table.Column<double>(type: "double", nullable: false, defaultValue: 2.0),
                    accent_color_hex = table.Column<string>(type: "varchar(16)", maxLength: 16, nullable: true),
                    sort_order = table.Column<int>(type: "int", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_ar_focus_cues", x => x.id);
                    table.ForeignKey(
                        name: "FK_ar_focus_cues_historical_places_place_id",
                        column: x => x.place_id,
                        principalTable: "historical_places",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_ar_focus_cues_historical_places_target_place_id",
                        column: x => x.target_place_id,
                        principalTable: "historical_places",
                        principalColumn: "id",
                        onDelete: ReferentialAction.SetNull);
                })
                .Annotation("MySQL:Charset", "utf8mb4");

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "aynali_carsi",
                columns: new[] { "ar_audio_auto_play", "ar_audio_track_id" },
                values: new object[] { true, null });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "cimenlik_kalesi",
                columns: new[] { "ar_audio_auto_play", "ar_audio_track_id" },
                values: new object[] { true, null });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "saat_kulesi",
                columns: new[] { "ar_audio_auto_play", "ar_audio_track_id" },
                values: new object[] { true, null });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "truva_ati",
                columns: new[] { "ar_audio_auto_play", "ar_audio_track_id" },
                values: new object[] { true, null });

            migrationBuilder.UpdateData(
                table: "historical_places",
                keyColumn: "id",
                keyValue: "yali_camii",
                columns: new[] { "ar_audio_auto_play", "ar_audio_track_id" },
                values: new object[] { true, null });

            migrationBuilder.CreateIndex(
                name: "IX_historical_places_ar_audio_track_id",
                table: "historical_places",
                column: "ar_audio_track_id");

            migrationBuilder.CreateIndex(
                name: "IX_ar_audio_tracks_created_at_utc",
                table: "ar_audio_tracks",
                column: "created_at_utc");

            migrationBuilder.CreateIndex(
                name: "IX_ar_focus_cues_place_id_sort_order",
                table: "ar_focus_cues",
                columns: new[] { "place_id", "sort_order" });

            migrationBuilder.CreateIndex(
                name: "IX_ar_focus_cues_place_id_start_seconds",
                table: "ar_focus_cues",
                columns: new[] { "place_id", "start_seconds" });

            migrationBuilder.CreateIndex(
                name: "IX_ar_focus_cues_target_place_id",
                table: "ar_focus_cues",
                column: "target_place_id");

            migrationBuilder.AddForeignKey(
                name: "FK_historical_places_ar_audio_tracks_ar_audio_track_id",
                table: "historical_places",
                column: "ar_audio_track_id",
                principalTable: "ar_audio_tracks",
                principalColumn: "id",
                onDelete: ReferentialAction.SetNull);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_historical_places_ar_audio_tracks_ar_audio_track_id",
                table: "historical_places");

            migrationBuilder.DropTable(
                name: "ar_audio_tracks");

            migrationBuilder.DropTable(
                name: "ar_focus_cues");

            migrationBuilder.DropIndex(
                name: "IX_historical_places_ar_audio_track_id",
                table: "historical_places");

            migrationBuilder.DropColumn(
                name: "ar_audio_auto_play",
                table: "historical_places");

            migrationBuilder.DropColumn(
                name: "ar_audio_track_id",
                table: "historical_places");
        }
    }
}
