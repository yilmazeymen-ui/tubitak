using System;
using Microsoft.EntityFrameworkCore.Migrations;
using MySql.EntityFrameworkCore.Metadata;

#nullable disable

namespace backend.Migrations
{
    /// <inheritdoc />
    public partial class AddAuditLogs : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "audit_logs",
                columns: table => new
                {
                    id = table.Column<long>(type: "bigint", nullable: false)
                        .Annotation("MySQL:ValueGenerationStrategy", MySQLValueGenerationStrategy.IdentityColumn),
                    created_at_utc = table.Column<DateTime>(type: "datetime(6)", nullable: false),
                    level = table.Column<string>(type: "varchar(16)", maxLength: 16, nullable: false),
                    category = table.Column<string>(type: "varchar(32)", maxLength: 32, nullable: false),
                    action = table.Column<string>(type: "varchar(80)", maxLength: 80, nullable: false),
                    actor_user_id = table.Column<Guid>(type: "char(36)", nullable: true),
                    actor_email = table.Column<string>(type: "varchar(256)", maxLength: 256, nullable: true),
                    actor_display_name = table.Column<string>(type: "varchar(100)", maxLength: 100, nullable: true),
                    actor_role = table.Column<string>(type: "varchar(32)", maxLength: 32, nullable: true),
                    target_type = table.Column<string>(type: "varchar(50)", maxLength: 50, nullable: true),
                    target_id = table.Column<string>(type: "varchar(100)", maxLength: 100, nullable: true),
                    target_display_name = table.Column<string>(type: "varchar(200)", maxLength: 200, nullable: true),
                    summary = table.Column<string>(type: "varchar(500)", maxLength: 500, nullable: false),
                    details_json = table.Column<string>(type: "text", nullable: true),
                    ip_address = table.Column<string>(type: "varchar(64)", maxLength: 64, nullable: true),
                    user_agent = table.Column<string>(type: "varchar(300)", maxLength: 300, nullable: true),
                    http_method = table.Column<string>(type: "varchar(10)", maxLength: 10, nullable: true),
                    request_path = table.Column<string>(type: "varchar(255)", maxLength: 255, nullable: true),
                    status_code = table.Column<int>(type: "int", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_audit_logs", x => x.id);
                    table.ForeignKey(
                        name: "FK_audit_logs_users_actor_user_id",
                        column: x => x.actor_user_id,
                        principalTable: "users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.SetNull);
                })
                .Annotation("MySQL:Charset", "utf8mb4");

            migrationBuilder.CreateIndex(
                name: "IX_audit_logs_actor_user_id_created_at_utc",
                table: "audit_logs",
                columns: new[] { "actor_user_id", "created_at_utc" });

            migrationBuilder.CreateIndex(
                name: "IX_audit_logs_category_created_at_utc",
                table: "audit_logs",
                columns: new[] { "category", "created_at_utc" });

            migrationBuilder.CreateIndex(
                name: "IX_audit_logs_created_at_utc",
                table: "audit_logs",
                column: "created_at_utc");

            migrationBuilder.CreateIndex(
                name: "IX_audit_logs_level_created_at_utc",
                table: "audit_logs",
                columns: new[] { "level", "created_at_utc" });

            migrationBuilder.CreateIndex(
                name: "IX_audit_logs_target_type_target_id",
                table: "audit_logs",
                columns: new[] { "target_type", "target_id" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "audit_logs");
        }
    }
}
