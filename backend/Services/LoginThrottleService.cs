using Microsoft.Extensions.Caching.Memory;

namespace backend.Services;

public sealed class LoginThrottleService(IMemoryCache cache)
{
    public const int MaxFailedAttemptsPerIp = 5;
    public static readonly TimeSpan LockoutDuration = TimeSpan.FromMinutes(15);
    private static readonly TimeSpan FailureWindow = TimeSpan.FromMinutes(15);

    private sealed class ThrottleState
    {
        public int FailedAttempts { get; set; }
        public DateTime? LockoutEndUtc { get; set; }
    }

    public bool IsBlocked(string normalizedEmail, string ipAddress, out TimeSpan retryAfter)
    {
        retryAfter = TimeSpan.Zero;
        var key = BuildKey(normalizedEmail, ipAddress);
        if (!cache.TryGetValue(key, out ThrottleState? state) || state is null)
        {
            return false;
        }

        lock (state)
        {
            var now = DateTime.UtcNow;
            if (state.LockoutEndUtc.HasValue && state.LockoutEndUtc.Value > now)
            {
                retryAfter = state.LockoutEndUtc.Value - now;
                return true;
            }

            if (state.LockoutEndUtc.HasValue && state.LockoutEndUtc.Value <= now)
            {
                state.LockoutEndUtc = null;
                state.FailedAttempts = 0;
            }

            return false;
        }
    }

    public bool RegisterFailure(string normalizedEmail, string ipAddress)
    {
        var key = BuildKey(normalizedEmail, ipAddress);
        var state = cache.GetOrCreate(key, entry =>
        {
            entry.SlidingExpiration = FailureWindow;
            return new ThrottleState();
        })!;

        lock (state)
        {
            var now = DateTime.UtcNow;
            if (state.LockoutEndUtc.HasValue && state.LockoutEndUtc.Value > now)
            {
                return true;
            }

            state.FailedAttempts++;
            if (state.FailedAttempts >= MaxFailedAttemptsPerIp)
            {
                state.LockoutEndUtc = now.Add(LockoutDuration);
                state.FailedAttempts = 0;
                cache.Set(key, state, new MemoryCacheEntryOptions
                {
                    AbsoluteExpiration = state.LockoutEndUtc
                });
                return true;
            }

            return false;
        }
    }

    public void Reset(string normalizedEmail, string ipAddress)
    {
        cache.Remove(BuildKey(normalizedEmail, ipAddress));
    }

    private static string BuildKey(string normalizedEmail, string ipAddress)
    {
        var ip = string.IsNullOrWhiteSpace(ipAddress) ? "unknown" : ipAddress.Trim();
        return $"login-throttle:{normalizedEmail}|{ip}";
    }
}
