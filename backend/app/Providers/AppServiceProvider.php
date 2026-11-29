<?php

namespace App\Providers;

use App\Coach\Model\ChatModel;
use App\Coach\Providers\FakeChatModel;
use App\Coach\Providers\FakeReplies;
use App\Coach\Providers\GeminiChatModel;
use App\Vision\Providers\FakeVideoUploader;
use App\Vision\Providers\FakeVisionModel;
use App\Vision\Providers\GeminiFiles;
use App\Vision\Providers\GeminiVisionModel;
use App\Vision\VideoUploader;
use App\Vision\VisionModel;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Client\Factory as Http;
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
            'gemini' => new GeminiChatModel(
                $app->make(Http::class),
                (string) config('vision.gemini.key'),
                (string) config('coach.gemini_model'),
            ),
            default => throw new InvalidArgumentException('Unknown COACH_MODEL "'.config('coach.model').'". Use "fake" or "gemini".'),
        });

        // Same idea for photos: scanners ask for a VisionModel.
        $this->app->bind(VisionModel::class, fn ($app) => match (config('vision.model')) {
            'fake' => new FakeVisionModel,
            'gemini' => new GeminiVisionModel(
                $app->make(Http::class),
                (string) config('vision.gemini.key'),
                (string) config('vision.gemini.model'),
                (int) config('vision.gemini.timeout'),
            ),
            default => throw new InvalidArgumentException('Unknown VISION_MODEL "'.config('vision.model').'". Use "fake" or "gemini".'),
        });
        $this->app->bind(VideoUploader::class, fn ($app) => config('vision.model') === 'gemini'
            ? new GeminiFiles($app->make(Http::class), (string) config('vision.gemini.key'))
            : new FakeVideoUploader);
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

        // Photo scans spend a shared daily quota (free tier) or money (paid),
        // so a per-minute and a per-day cap per user.
        RateLimiter::for('vision', fn (Request $request) => [
            Limit::perMinute(config('vision.per_minute'))->by('m'.$request->user()?->id),
            Limit::perDay(config('vision.per_day'))->by('d'.$request->user()?->id)
                ->response(fn () => response()->json([
                    'message' => "That's a lot of scanning for one day. The camera rests until tomorrow.",
                    'reason' => 'daily_limit',
                ], 429)),
        ]);

        // Trainer codes: few enough tries that guessing one is hopeless.
        RateLimiter::for('trainer-code', fn (Request $request) => Limit::perHour(20)
            ->by((string) $request->user()?->id));

        RateLimiter::for('chat', fn (Request $request) => Limit::perMinute(40)
            ->by((string) $request->user()?->id));

        RateLimiter::for('auth', fn (Request $request) => Limit::perMinute(10)
            ->by((string) $request->input('phone').'|'.$request->ip()));
    }
}
