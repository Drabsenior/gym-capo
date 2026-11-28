<?php

namespace App\Providers;

use App\Coach\Model\ChatModel;
use App\Coach\Providers\FakeChatModel;
use App\Coach\Providers\FakeReplies;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use InvalidArgumentException;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        // The coach talks to whichever model config/coach.php names. Code
        // that needs a model asks for the ChatModel interface and never
        // knows which one it got.
        $this->app->bind(ChatModel::class, fn ($app) => match (config('coach.model')) {
            'fake' => new FakeChatModel($app->make(FakeReplies::class), (int) config('coach.fake_delay_ms')),
            default => throw new InvalidArgumentException('Unknown COACH_MODEL "'.config('coach.model').'". Only "fake" exists so far.'),
        });
    }

    public function boot(): void
    {
        // First line of defence for sign-in and sign-up: 10 requests a minute
        // per phone + IP. The per-phone PIN lockout in AuthController is the
        // second.
        // Each coach message can run several tools (and, with a real model,
        // costs money), so a generous but firm cap per user.
        RateLimiter::for('coach', fn (Request $request) => Limit::perMinute(20)
            ->by((string) $request->user()?->id));

        RateLimiter::for('auth', fn (Request $request) => Limit::perMinute(10)
            ->by((string) $request->input('phone').'|'.$request->ip()));
    }
}
