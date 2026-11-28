<?php

namespace App\Http\Middleware;

use Closure;
use DateTimeZone;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * The app sends the phone's timezone (X-Timezone: Africa/Addis_Ababa) with
 * every request. Saving it on the user means "today", streaks and the
 * calendar follow the user's clock, and later features that run without a
 * request (reminders, the weekly review) know it too.
 */
class TrackTimezone
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();
        $tz = $request->header('X-Timezone');

        if ($user !== null && $tz !== null && $tz !== $user->timezone && $this->isValid($tz)) {
            $user->forceFill(['timezone' => $tz])->saveQuietly();
        }

        return $next($request);
    }

    private function isValid(string $tz): bool
    {
        // A bad header is ignored, never an error: the request is about a
        // weigh-in, not about the clock.
        return in_array($tz, DateTimeZone::listIdentifiers(), true);
    }
}
