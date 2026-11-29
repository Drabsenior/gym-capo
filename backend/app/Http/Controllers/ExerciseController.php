<?php

namespace App\Http\Controllers;

use App\Http\Resources\ExerciseResource;
use App\Models\Exercise;
use App\Services\ProgressionAdvisor;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

/** @group Exercises */
class ExerciseController extends Controller
{
    /**
     * Search the exercise library
     *
     * GET /exercises?search=bench&category=Chest
     */
    public function index(Request $request): AnonymousResourceCollection
    {
        $request->validate([
            'search' => ['nullable', 'string', 'max:60'],
            'category' => ['nullable', 'string', 'max:32'],
        ]);

        $search = trim($request->string('search')->toString());

        $exercises = Exercise::query()
            ->search($search)
            ->when($request->filled('category'), fn ($q) => $q->where('category', $request->input('category')))
            // Best matches first: names that start with the search, then
            // exercises with a photo (the well-documented staples), then A–Z.
            ->when($search !== '', fn ($q) => $q->orderByRaw('name LIKE ? DESC', [$search.'%']))
            ->orderByRaw('image_url IS NULL')
            ->orderBy('name')
            ->paginate(30)
            ->withQueryString();

        return ExerciseResource::collection($exercises);
    }

    /**
     * Exercise categories
     *
     * The category chips in the app come from the data, not a hardcoded list.
     */
    public function categories(): JsonResponse
    {
        return response()->json([
            'data' => Exercise::query()->distinct()->orderBy('category')->pluck('category'),
        ]);
    }

    /** One exercise */
    public function show(Exercise $exercise): ExerciseResource
    {
        return ExerciseResource::make($exercise)->detailed();
    }

    /**
     * Next-set suggestion
     *
     * What the user did last time and what to aim for now.
     * GET /exercises/{exercise}/suggestion
     */
    public function suggestion(Request $request, Exercise $exercise, ProgressionAdvisor $advisor): JsonResponse
    {
        // $advisor is created by the service container: type-hint a class in
        // a controller method and Laravel builds it for you.
        return response()->json([
            'data' => $advisor->suggest(
                $request->user(),
                $exercise,
                exceptWorkoutId: $request->integer('except_workout') ?: null,
            ),
        ]);
    }
}
