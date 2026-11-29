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
use Illuminate\Validation\ValidationException;
use RuntimeException;

/**
 * @group Camera
 *
 * The camera features. Scan photos are cleaned (EXIF stripped, shrunk),
 * sent to the vision model, and then thrown away: nothing is stored.
 */
class ScanController extends Controller
{
    use ScanFailures;

    public function __construct(private readonly ImagePrep $prep) {}

    /** Scan a machine */
    public function equipment(Request $request, EquipmentScanner $scanner): JsonResponse
    {
        return $this->scan($request, fn (string $jpeg) => $scanner->scan($jpeg));
    }

    /** Scan a meal */
    public function meal(Request $request, MealScanner $scanner): JsonResponse
    {
        return $this->scan($request, fn (string $jpeg) => $scanner->scan($jpeg));
    }

    /**
     * Machines the scanner knows
     *
     * Every machine the scanner knows, for "pick it yourself".
     */
    public function catalog(EquipmentCatalog $catalog): JsonResponse
    {
        return response()->json(['data' => $catalog->list()]);
    }

    /** One machine */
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
}
