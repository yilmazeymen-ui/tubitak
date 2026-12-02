using backend.Data;
using backend.Dtos;
using Microsoft.EntityFrameworkCore;

var builder = WebApplication.CreateBuilder(args);

// Add services to the container.
// Learn more about configuring OpenAPI at https://aka.ms/aspnet/openapi
builder.Services.AddOpenApi();

builder.Services.AddCors(options =>
{
    options.AddPolicy("FrontendPolicy", policy =>
        policy.AllowAnyOrigin()
              .AllowAnyMethod()
              .AllowAnyHeader());
});

var connectionString = builder.Configuration.GetConnectionString("DefaultConnection");
if (string.IsNullOrWhiteSpace(connectionString))
{
    throw new InvalidOperationException(
        "MySQL connection string 'ConnectionStrings:DefaultConnection' is not configured. " +
        "Set it via User Secrets (dotnet user-secrets set \"ConnectionStrings:DefaultConnection\" \"...\") " +
        "or the ConnectionStrings__DefaultConnection environment variable.");
}

builder.Services.AddDbContext<AppDbContext>(options =>
    options.UseMySQL(connectionString, mysqlOptions =>
        mysqlOptions.EnableRetryOnFailure()));

var app = builder.Build();

// Configure the HTTP request pipeline.
if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();
}
else
{
    app.UseHttpsRedirection();
}

app.UseCors("FrontendPolicy");

app.MapGet("/health/db", async (AppDbContext dbContext, CancellationToken cancellationToken) =>
{
    var canConnect = await dbContext.Database.CanConnectAsync(cancellationToken);
    return canConnect
        ? Results.Ok(new { status = "ok" })
        : Results.Problem("Database connection failed.", statusCode: StatusCodes.Status503ServiceUnavailable);
})
.WithName("GetDatabaseHealth");

app.MapGet("/api/places", async (AppDbContext dbContext, CancellationToken cancellationToken) =>
{
    var places = await dbContext.HistoricalPlaces
        .AsNoTracking()
        .Include(p => p.Photos)
        .Include(p => p.Sources)
        .OrderBy(p => p.StopNumber)
        .ToListAsync(cancellationToken);

    var dtos = places.Select(HistoricalPlaceDto.FromEntity).ToList();
    return Results.Ok(dtos);
})
.WithName("GetHistoricalPlaces");

app.MapGet("/api/places/{id}", async (string id, AppDbContext dbContext, CancellationToken cancellationToken) =>
{
    var place = await dbContext.HistoricalPlaces
        .AsNoTracking()
        .Include(p => p.Photos)
        .Include(p => p.Sources)
        .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);

    return place is null
        ? Results.NotFound(new { message = $"Historical place '{id}' was not found." })
        : Results.Ok(HistoricalPlaceDto.FromEntity(place));
})
.WithName("GetHistoricalPlaceById");

app.Run();
