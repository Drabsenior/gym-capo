<?php

namespace App\Http\Controllers\Scan;

use App\Http\Controllers\Controller;
use App\Services\ImagePrep;
use App\Vision\EquipmentCatalog;
use App\Vision\EquipmentScanner;
use App\Vision\MealScanner;
use App\Vision\VisionException;
use Closure;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Illuminate\Validation\ValidationException;
use RuntimeException;

/**
 * The camera features. Scan photos are cleaned (EXIF stripped, shrunk),
 * sent to the vision model, and then thrown away: nothing is stored.
 */
class ScanController extends Controller
{
    public function __construct(private readonly ImagePrep $prep) {}

    public function equipment(Request $request, EquipmentScanner $scanner): JsonResponse
    {
        return $this->scan($request, fn (string $jpeg) => $scanner->scan($jpeg));
    }

    public function meal(Request $request, MealScanner $scanner): JsonResponse
    {
        return $this->scan($request, fn (string $jpeg) => $scanner->scan($jpeg));
    }

    /** Every machine the scanner knows, for "pick it yourself". */
    public function catalog(EquipmentCatalog $catalog): JsonResponse
    {
        return response()->json(['data' => $catalog->list()]);
    }

    public function show(string $key, EquipmentCatalog $catalog): JsonResponse
    {
        abort_unless($catalog->has($key), 404);

        return response()->json(['data' => $catalog->detail($key)]);
    }

    /** @param  Closure(string): array<string, mixed>  $run */
    private function scan(Request $request, Closure $run): JsonResponse
    {
        $request->validate(['photo' => ['required', 'file', 'mimes:jpg,jpeg,png,webp', 'max:12288']]);

        try {
            $jpeg = $this->prep->jpeg($request->file('photo')->getContent(), config('vision.max_side'), 80)['jpeg'];
        } catch (RuntimeException) {
            throw ValidationException::withMessages(['photo' => "That photo didn't open. Try another one?"]);
        }

        try {
            return response()->json(['data' => $run($jpeg)]);
        } catch (VisionException $e) {
            return $this->failure($e);
        }
    }

    private function failure(VisionException $e): JsonResponse
    {
        return match ($e->reason) {
            'busy' => response()->json(['message' => $e->getMessage(), 'reason' => 'busy'], 429,
                $e->retryAfter ? ['Retry-After' => (string) $e->retryAfter] : []),
            'blocked' => response()->json(['message' => $e->getMessage(), 'reason' => 'blocked'], 422),
            default => (function () use ($e) {
                Log::warning('vision scan failed', ['error' => $e->getMessage()]);

                return response()->json(['message' => "The AI couldn't read that one. Try again?", 'reason' => 'failed'], 502);
            })(),
        };
    }
}
