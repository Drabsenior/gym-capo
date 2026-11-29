<?php

namespace App\Http\Controllers\Scan;

use App\Vision\VisionException;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Log;

/** A vision problem as a status and a message the app can show. */
trait ScanFailures
{
    private function failure(VisionException $e): JsonResponse
    {
        return match ($e->reason) {
            'busy' => response()->json(['message' => $e->getMessage(), 'reason' => 'busy'], 429,
                $e->retryAfter ? ['Retry-After' => (string) $e->retryAfter] : []),
            'blocked' => response()->json(['message' => $e->getMessage(), 'reason' => 'blocked'], 422),
            default => (function () use ($e) {
                Log::warning('vision request failed', ['error' => $e->getMessage()]);

                return response()->json(['message' => "The AI couldn't read that one. Try again?", 'reason' => 'failed'], 502);
            })(),
        };
    }
}
