<?php

namespace App\Coach\Tools;

use App\Models\User;
use App\Services\FoodDay;

class GetFoodLog implements CoachTool
{
    use NoInput;

    public function __construct(private FoodDay $day) {}

    public function name(): string
    {
        return 'get_food_log';
    }

    public function description(): string
    {
        return "Today's food log: what was eaten, calorie and macro totals, the daily calorie and protein targets (with a safe floor) and what's left. Values are estimates the user entered or adjusted.";
    }

    public function label(User $user, array $input): string
    {
        return "Checking today's food";
    }

    public function run(User $user, array $input): array
    {
        $day = $this->day->for($user, $user->localToday());
        $day['entries'] = array_map(fn ($e) => [
            'meal' => $e['meal']->value,
            'name' => $e['name'],
            'servings' => $e['servings'],
            'kcal' => $e['kcal'],
            'protein_g' => $e['protein_g'],
        ], $day['entries']);

        return $day;
    }
}
