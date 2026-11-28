<?php

namespace App\Services;

use App\Models\FoodEntry;
use App\Models\User;
use Carbon\CarbonImmutable;

/** One day of eating: the entries, the totals, and the targets. */
class FoodDay
{
    public function __construct(private NutritionTargets $targets) {}

    /** @return array<string, mixed> */
    public function for(User $user, CarbonImmutable $date): array
    {
        $entries = $user->foodEntries()->where('date', $date->toDateString())->orderBy('id')->get();
        $weight = (float) ($user->weighIns()->where('date', '<=', $date->toDateString())->latest('date')->value('weight_kg')
            ?? $user->profile?->start_weight_kg ?? 0);

        $totals = [
            'kcal' => (int) $entries->sum('kcal'),
            'protein_g' => round($entries->sum('protein_g'), 1),
            'carbs_g' => round($entries->sum('carbs_g'), 1),
            'fat_g' => round($entries->sum('fat_g'), 1),
        ];
        $targets = $user->profile ? $this->targets->for($user->profile, $weight) : null;

        return [
            'date' => $date->toDateString(),
            'entries' => $entries->map(fn (FoodEntry $e) => $this->entry($e))->all(),
            'totals' => $totals,
            'targets' => $targets,
            'remaining' => $targets === null ? null : [
                'kcal' => $targets['kcal'] - $totals['kcal'],
                'protein_g' => round($targets['protein_g'] - $totals['protein_g'], 1),
            ],
        ];
    }

    /** @return array<string, mixed> */
    public function entry(FoodEntry $e): array
    {
        return [
            'id' => $e->id,
            'meal' => $e->meal,
            'food_id' => $e->food_id,
            'name' => $e->name,
            'servings' => $e->servings,
            'kcal' => $e->kcal,
            'protein_g' => $e->protein_g,
            'carbs_g' => $e->carbs_g,
            'fat_g' => $e->fat_g,
        ];
    }
}
