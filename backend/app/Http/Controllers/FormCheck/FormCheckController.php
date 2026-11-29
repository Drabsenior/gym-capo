<?php

namespace App\Http\Controllers\FormCheck;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Scan\ScanFailures;
use App\Models\Exercise;
use App\Vision\FormChecker;
use App\Vision\VisionException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * @group Form check
 *
 * A video of the user's own set → technique feedback. Not stored anywhere.
 */
class FormCheckController extends Controller
{
    use ScanFailures;

    /** Check my form */
    public function store(Request $request, FormChecker $checker): JsonResponse
    {
        $data = $request->validate([
            'video' => ['required', 'file', 'mimetypes:video/mp4,video/quicktime', 'max:51200'],
            'exercise_id' => ['required', 'integer', 'exists:exercises,id'],
            // The app shows where the video goes and asks every time.
            'consent' => ['accepted'],
        ], ['consent.accepted' => 'Form check needs your OK to send the video to the AI.']);
        set_time_limit(180);
        $file = $request->file('video');

        try {
            return response()->json(['data' => $checker->check($file->getRealPath(), $file->getMimeType(), Exercise::find($data['exercise_id']))]);
        } catch (VisionException $e) {
            return $this->failure($e);
        }
    }
}
