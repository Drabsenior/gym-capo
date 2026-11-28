<?php

namespace App\Models;

use App\Enums\Meal;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['date', 'meal', 'food_id', 'name', 'servings', 'kcal', 'protein_g', 'carbs_g', 'fat_g'])]
class FoodEntry extends Model
{
    protected function casts(): array
    {
        return [
            'date' => 'immutable_date',
            'meal' => Meal::class,
            'servings' => 'float',
            'kcal' => 'integer',
            'protein_g' => 'float',
            'carbs_g' => 'float',
            'fat_g' => 'float',
        ];
    }

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    /** @return BelongsTo<Food, $this> */
    public function food(): BelongsTo
    {
        return $this->belongsTo(Food::class);
    }
}
