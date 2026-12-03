namespace backend.Services;

public interface IEmailSender
{
    Task SendVerificationCodeAsync(
        string toEmail,
        string code,
        TimeSpan validFor,
        CancellationToken cancellationToken = default);

    Task SendAccountExistsNoticeAsync(
        string toEmail,
        CancellationToken cancellationToken = default);
}
