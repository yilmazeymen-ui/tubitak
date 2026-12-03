using backend.Models;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace backend.Data.Configurations;

public class AuditLogConfiguration : IEntityTypeConfiguration<AuditLog>
{
    public void Configure(EntityTypeBuilder<AuditLog> builder)
    {
        builder.ToTable("audit_logs");

        builder.HasKey(l => l.Id);

        builder.Property(l => l.Id)
            .HasColumnName("id")
            .ValueGeneratedOnAdd();

        builder.Property(l => l.CreatedAtUtc)
            .HasColumnName("created_at_utc")
            .IsRequired();

        builder.Property(l => l.Level)
            .HasColumnName("level")
            .HasConversion<string>()
            .HasMaxLength(16)
            .IsRequired();

        builder.Property(l => l.Category)
            .HasColumnName("category")
            .HasConversion<string>()
            .HasMaxLength(32)
            .IsRequired();

        builder.Property(l => l.Action)
            .HasColumnName("action")
            .HasMaxLength(80)
            .IsRequired();

        builder.Property(l => l.ActorUserId)
            .HasColumnName("actor_user_id");

        builder.Property(l => l.ActorEmail)
            .HasColumnName("actor_email")
            .HasMaxLength(256);

        builder.Property(l => l.ActorDisplayName)
            .HasColumnName("actor_display_name")
            .HasMaxLength(100);

        builder.Property(l => l.ActorRole)
            .HasColumnName("actor_role")
            .HasMaxLength(32);

        builder.Property(l => l.TargetType)
            .HasColumnName("target_type")
            .HasMaxLength(50);

        builder.Property(l => l.TargetId)
            .HasColumnName("target_id")
            .HasMaxLength(100);

        builder.Property(l => l.TargetDisplayName)
            .HasColumnName("target_display_name")
            .HasMaxLength(200);

        builder.Property(l => l.Summary)
            .HasColumnName("summary")
            .HasMaxLength(500)
            .IsRequired();

        builder.Property(l => l.DetailsJson)
            .HasColumnName("details_json")
            .HasColumnType("text");

        builder.Property(l => l.IpAddress)
            .HasColumnName("ip_address")
            .HasMaxLength(64);

        builder.Property(l => l.UserAgent)
            .HasColumnName("user_agent")
            .HasMaxLength(300);

        builder.Property(l => l.HttpMethod)
            .HasColumnName("http_method")
            .HasMaxLength(10);

        builder.Property(l => l.RequestPath)
            .HasColumnName("request_path")
            .HasMaxLength(255);

        builder.Property(l => l.StatusCode)
            .HasColumnName("status_code");

        builder.HasOne(l => l.ActorUser)
            .WithMany()
            .HasForeignKey(l => l.ActorUserId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasIndex(l => l.CreatedAtUtc);
        builder.HasIndex(l => new { l.Category, l.CreatedAtUtc });
        builder.HasIndex(l => new { l.Level, l.CreatedAtUtc });
        builder.HasIndex(l => new { l.ActorUserId, l.CreatedAtUtc });
        builder.HasIndex(l => new { l.TargetType, l.TargetId });
    }
}
