<?php

namespace App\Http\Controllers\Import;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Scan\ScanFailures;
use App\Import\LinkPreview;
use App\Import\WorkoutImporter;
use App\Vision\VisionException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;

/**
 * @group Workout import
 *
 * A shared video → a draft routine (not saved until the user says so).
 */
class ImportController extends Controller
{
    use ScanFailures;

    /** Import from a link */
    public function link(Request $request, WorkoutImporter $importer): JsonResponse
    {
        $data = $request->validate([
            'url' => ['required', 'url:https', 'max:500', function ($attr, $value, $fail) {
                if (LinkPreview::platform($value) === null) {
                    $fail('Paste a TikTok, YouTube or Instagram link.');
                }
            }],
            'caption' => ['nullable', 'string', 'max:2000'],
        ]);

        try {
            return response()->json(['data' => $importer->fromLink($request->user(), $data['url'], $data['caption'] ?? null)]);
        } catch (VisionException $e) {
            if ($e->getMessage() === 'no_caption') {
                throw ValidationException::withMessages(['caption' => "We couldn't read that post. Paste its caption and we'll work from that."]);
            }

            return $this->failure($e);
        }
    }

    /**
     * Import from a saved video
     *
     * A video saved to the phone (TikTok's own "Save video" button).
     */
    public function video(Request $request, WorkoutImporter $importer): JsonResponse
    {
        $request->validate(['video' => ['required', 'file', 'mimetypes:video/mp4,video/quicktime', 'max:51200']]);
        set_time_limit(180);
        $file = $request->file('video');

        try {
            return response()->json(['data' => $importer->fromVideo($request->user(), $file->getRealPath(), $file->getMimeType())]);
        } catch (VisionException $e) {
            return $this->failure($e);
        }
    }
}
