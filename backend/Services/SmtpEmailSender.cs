using MailKit.Net.Smtp;
using MailKit.Security;
using Microsoft.Extensions.Options;
using MimeKit;

namespace backend.Services;

public sealed class SmtpEmailSender(
    IOptions<SmtpOptions> options,
    IHostEnvironment environment,
    ILogger<SmtpEmailSender> logger) : IEmailSender
{
    public async Task SendVerificationCodeAsync(
        string toEmail,
        string code,
        TimeSpan validFor,
        CancellationToken cancellationToken = default)
    {
        var smtp = options.Value;
        var validMinutes = Math.Max(1, (int)Math.Ceiling(validFor.TotalMinutes));

        if (!smtp.Enabled || string.IsNullOrWhiteSpace(smtp.Host))
        {
            if (environment.IsDevelopment())
            {
                logger.LogWarning(
                    "[DEV EMAIL FALLBACK] {Email} için tek kullanımlık doğrulama kodu: {Code} (Geçerlilik: {Minutes} dakika)",
                    toEmail,
                    code,
                    validMinutes);
                return;
            }

            throw new InvalidOperationException(
                "SMTP e-posta ayarları yapılandırılmadığı için doğrulama kodu gönderilemiyor.");
        }

        var fromEmail = string.IsNullOrWhiteSpace(smtp.FromEmail) ? smtp.Username : smtp.FromEmail;
        if (string.IsNullOrWhiteSpace(fromEmail))
        {
            throw new InvalidOperationException("SMTP gönderici e-posta adresi (Smtp:FromEmail) yapılandırılmamış.");
        }

        var message = new MimeMessage();
        message.From.Add(new MailboxAddress(
            string.IsNullOrWhiteSpace(smtp.FromName) ? "Adım Adım Çanakkale" : smtp.FromName,
            fromEmail));
        message.To.Add(MailboxAddress.Parse(toEmail));
        message.Subject = "Adım Adım Çanakkale - E-posta Doğrulama Kodu";

        var bodyBuilder = new BodyBuilder
        {
            TextBody =
                $"Merhaba,\n\n" +
                $"Adım Adım Çanakkale hesabınızı oluşturmak için tek kullanımlık doğrulama kodunuz:\n\n" +
                $"{code}\n\n" +
                $"Bu kod {validMinutes} dakika boyunca geçerlidir ve yalnızca bir kez kullanılabilir.\n" +
                $"Eğer bu isteği siz yapmadıysanız bu e-postayı görmezden gelebilirsiniz.",
            HtmlBody =
                $"""
                <div style="font-family: Arial, sans-serif; max-width: 480px; margin: 0 auto; padding: 24px; color: #1e293b; border: 1px solid #e2e8f0; border-radius: 12px;">
                  <h2 style="margin-top: 0; color: #0f172a;">E-posta Doğrulama Kodu</h2>
                  <p>Merhaba,</p>
                  <p><strong>Adım Adım Çanakkale</strong> hesabınızı oluşturmak için aşağıdaki tek kullanımlık doğrulama kodunu kullanın:</p>
                  <div style="margin: 24px 0; padding: 16px; background-color: #f1f5f9; border-radius: 10px; text-align: center; font-size: 28px; font-weight: bold; letter-spacing: 8px; color: #0f172a;">
                    {code}
                  </div>
                  <p style="font-size: 13px; color: #475569;">Bu kod <strong>{validMinutes} dakika</strong> boyunca geçerlidir ve yalnızca bir kez kullanılabilir.</p>
                  <p style="font-size: 12px; color: #64748b; margin-bottom: 0;">Eğer bu isteği siz yapmadıysanız bu e-postayı güvenle görmezden gelebilirsiniz.</p>
                </div>
                """
        };

        message.Body = bodyBuilder.ToMessageBody();

        await SendMessageAsync(smtp, message, cancellationToken);
    }

    public async Task SendAccountExistsNoticeAsync(
        string toEmail,
        CancellationToken cancellationToken = default)
    {
        var smtp = options.Value;

        if (!smtp.Enabled || string.IsNullOrWhiteSpace(smtp.Host))
        {
            if (environment.IsDevelopment())
            {
                logger.LogWarning(
                    "[DEV EMAIL FALLBACK] {Email} için zaten kayıtlı hesap bilgilendirmesi gönderildi.",
                    toEmail);
                return;
            }

            throw new InvalidOperationException(
                "SMTP e-posta ayarları yapılandırılmadığı için bilgilendirme e-postası gönderilemiyor.");
        }

        var fromEmail = string.IsNullOrWhiteSpace(smtp.FromEmail) ? smtp.Username : smtp.FromEmail;
        if (string.IsNullOrWhiteSpace(fromEmail))
        {
            throw new InvalidOperationException("SMTP gönderici e-posta adresi (Smtp:FromEmail) yapılandırılmamış.");
        }

        var message = new MimeMessage();
        message.From.Add(new MailboxAddress(
            string.IsNullOrWhiteSpace(smtp.FromName) ? "Adım Adım Çanakkale" : smtp.FromName,
            fromEmail));
        message.To.Add(MailboxAddress.Parse(toEmail));
        message.Subject = "Adım Adım Çanakkale - Hesap Bilgilendirmesi";

        var bodyBuilder = new BodyBuilder
        {
            TextBody =
                "Merhaba,\n\n" +
                "Bu e-posta adresi ile Adım Adım Çanakkale'de zaten kayıtlı bir hesabınız bulunmaktadır. " +
                "Mevcut hesabınızla giriş yapabilirsiniz.\n\n" +
                "Eğer bu kayıt denemesini siz yapmadıysanız bu e-postayı güvenle görmezden gelebilirsiniz.",
            HtmlBody =
                """
                <div style="font-family: Arial, sans-serif; max-width: 480px; margin: 0 auto; padding: 24px; color: #1e293b; border: 1px solid #e2e8f0; border-radius: 12px;">
                  <h2 style="margin-top: 0; color: #0f172a;">Hesap Bilgilendirmesi</h2>
                  <p>Merhaba,</p>
                  <p>Bu e-posta adresi ile <strong>Adım Adım Çanakkale</strong> sisteminde zaten kayıtlı bir hesabınız bulunmaktadır. Mevcut bilgilerinizle giriş yapabilirsiniz.</p>
                  <p style="font-size: 12px; color: #64748b; margin-bottom: 0;">Eğer bu kayıt denemesini siz yapmadıysanız bu e-postayı güvenle görmezden gelebilirsiniz.</p>
                </div>
                """
        };

        message.Body = bodyBuilder.ToMessageBody();

        await SendMessageAsync(smtp, message, cancellationToken);
    }

    private static async Task SendMessageAsync(
        SmtpOptions smtp,
        MimeMessage message,
        CancellationToken cancellationToken)
    {
        using var client = new SmtpClient();
        var secureSocketOptions = smtp.UseSsl
            ? (smtp.Port == 465 ? SecureSocketOptions.SslOnConnect : SecureSocketOptions.StartTls)
            : SecureSocketOptions.None;

        await client.ConnectAsync(smtp.Host, smtp.Port, secureSocketOptions, cancellationToken);

        if (!string.IsNullOrWhiteSpace(smtp.Username))
        {
            await client.AuthenticateAsync(smtp.Username, smtp.Password, cancellationToken);
        }

        await client.SendAsync(message, cancellationToken);
        await client.DisconnectAsync(true, cancellationToken);
    }
}
