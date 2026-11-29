<?php

namespace App\Http\Controllers\Body;

use App\Http\Controllers\Controller;
use App\Http\Requests\Body\LogFoodBatchRequest;
use App\Http\Requests\Body\LogFoodRequest;
use App\Models\Food;
use App\Models\FoodEntry;
use App\Models\User;
use App\Services\FoodDay;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

/** @group Food, body & lifestyle */
class FoodController extends Controller
{
    /**
     * Food catalog
     *
     * The catalog, plus the foods this user logged most recently, for one-tap re-logging.
     */
    public function foods(Request $request): JsonResponse
    {
        $request->validate(['search' => ['nullable', 'string', 'max:60'], 'category' => ['nullable', 'string', 'max:24']]);

        $foods = Food::query()
            ->search((string) $request->input('search'))
            ->when($request->filled('category'), fn ($q) => $q->where('category', $request->input('category')))
            ->orderBy('name')
            ->limit(100)
            ->get();

        $recent = $request->user()->foodEntries()
            ->whereNotNull('food_id')
            ->latest('id')
            ->limit(40)
            ->pluck('food_id')
            ->unique()
            ->take(8)
            ->values();

        return response()->json(['data' => $foods, 'recent' => $recent]);
    }

    /**
     * A day of food
     *
     * GET /food-log?date=2026-11-28 (default: today where the user is).
     */
    public function day(Request $request, FoodDay $day): JsonResponse
    {
        $request->validate(['date' => ['nullable', 'date_format:Y-m-d']]);
        $user = $request->user();
        $date = $request->filled('date') ? CarbonImmutable::parse($request->input('date')) : $user->localToday();

        return response()->json(['data' => $day->for($user, $date)]);
    }

    /** Log a food */
    public function store(LogFoodRequest $request, FoodDay $day): JsonResponse
    {
        $data = $request->validated();
        $entry = $this->log($request->user(), $data['date'], $data['meal'], $data);

        return response()->json(['data' => $day->for($request->user(), $entry->date)], 201);
    }

    /**
     * Log a whole meal
     *
     * Several foods into one meal, all or nothing (a confirmed meal scan).
     */
    public function storeMany(LogFoodBatchRequest $request, FoodDay $day): JsonResponse
    {
        $data = $request->validated();
        $user = $request->user();

        $entries = DB::transaction(fn () => collect($data['items'])
            ->map(fn (array $item) => $this->log($user, $data['date'], $data['meal'], $item)));

        return response()->json(['data' => $day->for($user, $entries->first()->date)], 201);
    }

    /**
     * Edit a food entry
     *
     * Changing servings rescales the nutrition (unless new numbers were
     * sent too); changing a number just changes that number.
     */
    public function update(LogFoodRequest $request, FoodEntry $entry, FoodDay $day): JsonResponse
    {
        Gate::authorize('own', $entry);
        $data = $request->validated();

        if (isset($data['servings']) && $entry->servings > 0) {
            $scale = $data['servings'] / $entry->servings;
            foreach (['kcal', 'protein_g', 'carbs_g', 'fat_g'] as $field) {
                $data[$field] ??= $field === 'kcal'
                    ? (int) round($entry->kcal * $scale)
                    : round($entry->{$field} * $scale, 1);
            }
        }
        $entry->update($data);

        return response()->json(['data' => $day->for($request->user(), $entry->date)]);
    }

    /** Delete a food entry */
    public function destroy(Request $request, FoodEntry $entry, FoodDay $day): JsonResponse
    {
        Gate::authorize('own', $entry);
        $date = $entry->date;
        $entry->delete();

        return response()->json(['data' => $day->for($request->user(), $date)]);
    }

    /** @param  array<string, mixed>  $item  food_id + servings, or a name and numbers */
    private function log(User $user, string $date, string $meal, array $item): FoodEntry
    {
        $food = isset($item['food_id']) ? Food::find($item['food_id']) : null;
        $servings = (float) ($item['servings'] ?? 1);

        return $user->foodEntries()->create([
            'date' => $date,
            'meal' => $meal,
            'food_id' => $food?->id,
            'name' => $item['name'] ?? $food->name,
            'servings' => $servings,
            ...$this->nutrition($food, $servings, $item),
        ]);
    }

    /** @return array{kcal: int, protein_g: float, carbs_g: float, fat_g: float} */
    private function nutrition(?Food $food, float $servings, array $override): array
    {
        $scaled = fn (string $field) => $food === null ? 0.0 : $food->{$field} * $servings;

        return [
            'kcal' => (int) ($override['kcal'] ?? round($scaled('kcal'))),
            'protein_g' => round((float) ($override['protein_g'] ?? $scaled('protein_g')), 1),
            'carbs_g' => round((float) ($override['carbs_g'] ?? $scaled('carbs_g')), 1),
            'fat_g' => round((float) ($override['fat_g'] ?? $scaled('fat_g')), 1),
        ];
    }
}
