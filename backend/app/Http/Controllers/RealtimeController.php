<?php

namespace App\Http\Controllers;

use Illuminate\Http\JsonResponse;

/**
 * How the app reaches the WebSocket server. The key is public by design
 * (it names the app; the secret stays here and signs channel access), so
 * the phone fetches it instead of having it baked into each build.
 */
class RealtimeController extends Controller
{
    public function __invoke(): JsonResponse
    {
        $reverb = config('broadcasting.connections.reverb');

        return response()->json([
            'enabled' => config('broadcasting.default') === 'reverb' && filled($reverb['key'] ?? null),
            'key' => $reverb['key'] ?? null,
            'host' => $reverb['public']['host'] ?? null,
            'port' => $reverb['public']['port'] ?? 8080,
            'scheme' => $reverb['public']['scheme'] ?? 'http',
        ]);
    }
}
