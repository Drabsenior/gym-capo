<?php

namespace App\Http\Controllers\Routines;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Workouts\WorkoutController;
use App\Models\Routine;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;

/**
 * @group Routines
 *
 * Saved workout plans (usually imported from a video), and starting one.
 */
class RoutineController extends Controller
{
    /** Saved routines */
    public function index(Request $request): JsonResponse
    {
        $routines = $request->user()->routines()->with('exercises.exercise')->latest()->get();

        return response()->json(['data' => $routines->map(fn (Routine $r) => $this->present($r))]);
    }

    /** Save a routine */
    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:80'],
            'source' => ['required', Rule::in(['tiktok', 'youtube', 'instagram', 'video', 'manual'])],
            'source_url' => ['nullable', 'url:https', 'max:500'],
            'source_author' => ['nullable', 'string', 'max:120'],
            'notes' => ['nullable', 'string', 'max:500'],
            'exercises' => ['required', 'array', 'min:1', 'max:20'],
            'exercises.*.exercise_id' => ['required', 'integer', 'exists:exercises,id'],
            'exercises.*.sets' => ['required', 'integer', 'between:1,10'],
            'exercises.*.reps' => ['required', 'string', 'regex:/^(\d{1,3}(-\d{1,3})?|\d{1,3}s|amrap)$/i'],
            'exercises.*.rest_seconds' => ['nullable', 'integer', 'between:0,600'],
            'exercises.*.note' => ['nullable', 'string', 'max:160'],
        ], ['exercises.*.exercise_id.required' => 'Pick an exercise from the library for every line.']);

        $routine = DB::transaction(function () use ($request, $data) {
            $routine = $request->user()->routines()->create($data);
            foreach ($data['exercises'] as $i => $e) {
                $routine->exercises()->create([...$e, 'reps' => strtolower($e['reps']), 'position' => $i + 1]);
            }

            return $routine;
        });

        return response()->json(['data' => $this->present($routine->load('exercises.exercise'))], 201);
    }

    /** Delete a routine */
    public function destroy(Routine $routine): Response
    {
        Gate::authorize('own', $routine);
        $routine->delete();

        return response()->noContent();
    }

    /**
     * Start a routine
     *
     * Starts a workout from the routine; its exercises become "up next" in the app.
     */
    public function start(Request $request, Routine $routine): JsonResponse
    {
        Gate::authorize('own', $routine);
        $user = $request->user();

        if ($user->workouts()->active()->exists()) {
            return response()->json(['message' => 'Finish or discard the workout you have going first.'], 409);
        }

        $workout = $user->workouts()->create(['name' => $routine->name, 'routine_id' => $routine->id, 'started_at' => now()]);

        return WorkoutController::full($workout)->response()->setStatusCode(201);
    }

    private function present(Routine $r): array
    {
        return [
            'id' => $r->id,
            'name' => $r->name,
            'source' => $r->source,
            'source_url' => $r->source_url,
            'source_author' => $r->source_author,
            'notes' => $r->notes,
            'exercises' => $r->exercises->map->present()->all(),
            'created_at' => $r->created_at->toIso8601String(),
        ];
    }
}
