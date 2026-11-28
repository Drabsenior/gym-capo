<?php

namespace App\Http\Controllers\Workouts;

use App\Http\Controllers\Controller;
use App\Http\Requests\Workouts\StoreWorkoutSetRequest;
use App\Http\Resources\WorkoutSetResource;
use App\Models\Workout;
use App\Models\WorkoutExercise;
use App\Models\WorkoutSet;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Gate;

class WorkoutSetController extends Controller
{
    public function store(StoreWorkoutSetRequest $request, Workout $workout, WorkoutExercise $workoutExercise): JsonResponse
    {
        Gate::authorize('own', $workout);

        $set = $workoutExercise->sets()->create([
            ...$request->validated(),
            'position' => ($workoutExercise->sets()->max('position') ?? 0) + 1,
            'completed_at' => now(),
        ]);

        return WorkoutSetResource::make($set)->response()->setStatusCode(201);
    }

    public function update(StoreWorkoutSetRequest $request, Workout $workout, WorkoutExercise $workoutExercise, WorkoutSet $set): WorkoutSetResource
    {
        Gate::authorize('own', $workout);
        $set->update($request->validated());

        return WorkoutSetResource::make($set);
    }

    public function destroy(Workout $workout, WorkoutExercise $workoutExercise, WorkoutSet $set): Response
    {
        Gate::authorize('own', $workout);
        $set->delete();

        return response()->noContent();
    }
}
