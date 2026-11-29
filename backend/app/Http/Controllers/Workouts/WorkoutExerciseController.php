<?php

namespace App\Http\Controllers\Workouts;

use App\Http\Controllers\Controller;
use App\Http\Requests\Workouts\StoreWorkoutExerciseRequest;
use App\Http\Requests\Workouts\UpdateWorkoutExerciseRequest;
use App\Http\Resources\WorkoutExerciseResource;
use App\Models\Workout;
use App\Models\WorkoutExercise;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Gate;

/** @group Workouts */
class WorkoutExerciseController extends Controller
{
    /** Add an exercise */
    public function store(StoreWorkoutExerciseRequest $request, Workout $workout): JsonResponse
    {
        Gate::authorize('own', $workout);

        $entry = $workout->workoutExercises()->create([
            ...$request->validated(),
            'position' => ($workout->workoutExercises()->max('position') ?? 0) + 1,
            'started_at' => now(),
        ]);

        return WorkoutExerciseResource::make($entry->load('exercise', 'sets'))
            ->response()
            ->setStatusCode(201);
    }

    /**
     * Update an exercise (machine, variation, difficulty)
     *
     * Rating the difficulty marks the exercise as done.
     */
    public function update(UpdateWorkoutExerciseRequest $request, Workout $workout, WorkoutExercise $workoutExercise): WorkoutExerciseResource
    {
        Gate::authorize('own', $workout);

        $data = $request->validated();
        if (($data['difficulty'] ?? null) !== null && $workoutExercise->finished_at === null) {
            $data['finished_at'] = now();
        }
        $workoutExercise->update($data);

        return WorkoutExerciseResource::make($workoutExercise->load('exercise', 'sets'));
    }

    /** Remove an exercise */
    public function destroy(Workout $workout, WorkoutExercise $workoutExercise): Response
    {
        Gate::authorize('own', $workout);
        $workoutExercise->delete();

        return response()->noContent();
    }
}
