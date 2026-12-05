using backend.Services;
using Microsoft.Extensions.Caching.Memory;

namespace backend.Tests;

public class SecurityAndValidationTests
{
    [Theory]
    [InlineData("Kisa1A", false)]
    [InlineData("hepsikucuk123", false)]
    [InlineData("HEPSIBUYUK123", false)]
    [InlineData("RakamsizParola", false)]
    [InlineData("GucluParola123", true)]
    public void PasswordPolicy_ValidatesExpectedRules(string password, bool expectedValid)
    {
        var error = PasswordPolicy.Validate(password);
        Assert.Equal(expectedValid, error is null);
    }

    [Fact]
    public void SlugHelper_NormalizesTurkishCharactersAndAddsUniqueSuffix()
    {
        var id1 = SlugHelper.GeneratePlaceId("Çanakkale Aynalı Çarşı & Şehir İskelesi");
        var id2 = SlugHelper.GeneratePlaceId("Çanakkale Aynalı Çarşı & Şehir İskelesi");

        Assert.StartsWith("canakkale_aynali_carsi_sehir_iskelesi_", id1);
        Assert.NotEqual(id1, id2);
        Assert.DoesNotContain("ç", id1);
        Assert.DoesNotContain("ş", id1);
        Assert.DoesNotContain("ı", id1);
    }

    [Fact]
    public void SubmissionLimits_ValidatesCoordinatesSymbolAndRequiredFields()
    {
        var validError = SubmissionLimits.ValidateSubmissionFields(
            cityId: 17,
            name: "Çimenlik Kalesi",
            subtitle: "Boğaz Savunma Kalesi",
            category: "castle",
            era: "ottoman",
            yearLabel: "1462",
            latitude: 40.1469,
            longitude: 26.3991,
            symbolType: "castle",
            summary: "Fatih Sultan Mehmed döneminde yapılmıştır.",
            history: "1462 yılında inşa edildi.",
            culturalNote: "Deniz Müzesi içindedir.",
            address: "Fevzipaşa Mah., Merkez / Çanakkale",
            sources: ["Çanakkale Deniz Müzesi"]);
        Assert.Null(validError);

        var invalidCityError = SubmissionLimits.ValidateSubmissionFields(
            cityId: 99,
            name: "Test",
            subtitle: "Alt",
            category: "castle",
            era: "ottoman",
            yearLabel: "1462",
            latitude: 40.1,
            longitude: 26.4,
            symbolType: "castle",
            summary: "Özet",
            history: null,
            culturalNote: null,
            address: "Adres");
        Assert.NotNull(invalidCityError);

        var invalidSymbolError = SubmissionLimits.ValidateSubmissionFields(
            cityId: 17,
            name: "Test",
            subtitle: "Alt",
            category: "castle",
            era: "ottoman",
            yearLabel: "1462",
            latitude: 40.1,
            longitude: 26.4,
            symbolType: "invalidSymbol",
            summary: "Özet",
            history: null,
            culturalNote: null,
            address: "Adres");
        Assert.NotNull(invalidSymbolError);

        Assert.True(SubmissionLimits.TryNormalizeSymbolType("CLOCKTOWER", out var normalized));
        Assert.Equal("clockTower", normalized);
    }

    [Fact]
    public void LoginThrottleService_BlocksAfterMaxFailures_AndUnblocksAfterReset()
    {
        using var cache = new MemoryCache(new MemoryCacheOptions());
        var throttle = new LoginThrottleService(cache);
        const string email = "user@example.com";
        const string ip = "10.0.0.1";

        Assert.False(throttle.IsBlocked(email, ip, out _));

        for (var i = 0; i < LoginThrottleService.MaxFailedAttemptsPerIp - 1; i++)
        {
            Assert.False(throttle.RegisterFailure(email, ip));
            Assert.False(throttle.IsBlocked(email, ip, out _));
        }

        // 5. başarısız deneme kilitlemeli
        Assert.True(throttle.RegisterFailure(email, ip));
        Assert.True(throttle.IsBlocked(email, ip, out var retryAfter));
        Assert.True(retryAfter > TimeSpan.Zero);

        // Reset sonrası tekrar açılmalı
        throttle.Reset(email, ip);
        Assert.False(throttle.IsBlocked(email, ip, out _));
    }
}
