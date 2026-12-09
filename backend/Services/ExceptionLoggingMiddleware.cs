using backend.Models;

namespace backend.Services;

public class ExceptionLoggingMiddleware(
    RequestDelegate next,
    ILogger<ExceptionLoggingMiddleware> logger)
{
    public async Task InvokeAsync(HttpContext context, AuditLogService auditLogService)
    {
        try
        {
            await next(context);
        }
        catch (OperationCanceledException) when (context.RequestAborted.IsCancellationRequested)
        {
            // Client aborted the request; no need to log as an unhandled server error.
            throw;
        }
        catch (Exception ex)
        {
            logger.LogError(
                ex,
                "Yakalanmayan sunucu hatası. Method: {Method}, Path: {Path}, TraceId: {TraceId}",
                context.Request.Method,
                context.Request.Path.Value,
                context.TraceIdentifier);

            await auditLogService.WriteAsync(
                new AuditLogEntry(
                    Category: AuditLogCategory.System,
                    Action: "System.UnhandledException",
                    Summary: $"{context.Request.Method} {context.Request.Path.Value} isteğinde beklenmeyen hata: {ex.GetType().Name}",
                    Level: AuditLogLevel.Error,
                    TargetType: "Endpoint",
                    TargetId: context.Request.Path.Value,
                    Details: new
                    {
                        exceptionType = ex.GetType().FullName,
                        message = ex.Message,
                        traceId = context.TraceIdentifier
                    },
                    StatusCode: StatusCodes.Status500InternalServerError),
                CancellationToken.None);

            if (!context.Response.HasStarted)
            {
                var allowOrigin = context.Response.Headers["Access-Control-Allow-Origin"].ToString();
                var allowCredentials = context.Response.Headers["Access-Control-Allow-Credentials"].ToString();
                var vary = context.Response.Headers["Vary"].ToString();

                context.Response.Clear();

                if (!string.IsNullOrEmpty(allowOrigin))
                {
                    context.Response.Headers["Access-Control-Allow-Origin"] = allowOrigin;
                }
                if (!string.IsNullOrEmpty(allowCredentials))
                {
                    context.Response.Headers["Access-Control-Allow-Credentials"] = allowCredentials;
                }
                if (!string.IsNullOrEmpty(vary))
                {
                    context.Response.Headers["Vary"] = vary;
                }

                context.Response.StatusCode = StatusCodes.Status500InternalServerError;
                context.Response.ContentType = "application/json; charset=utf-8";
                await context.Response.WriteAsJsonAsync(new
                {
                    message = "Beklenmeyen bir sunucu hatası oluştu.",
                    traceId = context.TraceIdentifier
                });
            }
        }
    }
}
