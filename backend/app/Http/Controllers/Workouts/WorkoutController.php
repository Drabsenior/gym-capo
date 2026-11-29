<?php

namespace App\Http\Controllers\Workouts;

use App\Http\Controllers\Controller;
use App\Http\Resources\WorkoutResource;
use App\Models\Workout;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\ValidationException;

/** @group Workouts */
class WorkoutController extends Controller
{
    /**
     * Workout history
     *
     * History, newest first.
     */
    public function index(Request $request): AnonymousResourceCollection
    {
        $workouts = $request->user()->workouts()
            ->whereNotNull('finished_at')
            ->with('workoutExercises.exercise', 'workoutExercises.sets')
            ->latest('started_at')
            ->paginate(20);

        return WorkoutResource::collection($workouts);
    }

    /**
     * Start a workout
     *
     * Start a workout. If one is already running, return that one instead of
     * making a second: a retried request (bad gym Wi-Fi) is harmless.
     */
    public function store(Request $request): JsonResponse
    {
        $data = $request->validate(['name' => ['nullable', 'string', 'max:60']]);
        $user = $request->user();

        $active = $user->workouts()->active()->first();
        if ($active !== null) {
            return $this->full($active)->response()->setStatusCode(200);
        }

        $workout = $user->workouts()->create([
            'name' => $data['name'] ?? null,
            'started_at' => now(),
        ]);

        return $this->full($workout)->response()->setStatusCode(201);
    }

    /**
     * The workout in progress
     *
     * 204 when there is none.
     */
    public function active(Request $request): WorkoutResource|Response
    {
        $workout = $request->user()->workouts()->active()->first();

        return $workout ? $this->full($workout) : response()->noContent();
    }

    /** One workout */
    public function show(Workout $workout): WorkoutResource
    {
        Gate::authorize('own', $workout);

        return $this->full($workout);
    }

    /** Finish a workout */
    public function finish(Workout $workout): WorkoutResource
    {
        Gate::authorize('own', $workout);

        if (! $workout->isActive()) {
            return $this->full($workout)->additional(['milestones_achieved' => []]); // already finished: nothing to do
        }

        if (! $workout->sets()->exists()) {
            throw ValidationException::withMessages([
                'workout' => 'Log at least one set before finishing, or discard the workout.',
            ]);
        }

        // Close any exercise still open, so "time on machine" has an end.
        $workout->workoutExercises()->whereNull('finished_at')->update(['finished_at' => now()]);
        $workout->update(['finished_at' => now()]);

        // A new top lift or the Nth workout may have completed a milestone.
        return $this->full($workout->refresh())
            ->additional(['milestones_achieved' => $this->milestonesAchieved($workout->user)]);
    }

    /** Discard a workout */
    public function destroy(Workout $workout): Response
    {
        Gate::authorize('own', $workout);
        $workout->delete();

        return response()->noContent();
    }

    public static function full(Workout $workout): WorkoutResource
    {
        return WorkoutResource::make($workout->load('workoutExercises.exercise', 'workoutExercises.sets', 'routine.exercises.exercise'));
    }
}
