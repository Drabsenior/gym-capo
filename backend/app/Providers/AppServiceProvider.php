<?php

namespace App\Providers;

use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        //
    }

    public function boot(): void
    {
        // First line of defence for sign-in and sign-up: 10 requests a minute
        // per phone + IP. The per-phone PIN lockout in AuthController is the
        // second.
        RateLimiter::for('auth', fn (Request $request) => Limit::perMinute(10)
            ->by((string) $request->input('phone').'|'.$request->ip()));
    }
}
