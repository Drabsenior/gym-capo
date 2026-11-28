<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;

#[Fillable(['name', 'emoji', 'category', 'serving', 'kcal', 'protein_g', 'carbs_g', 'fat_g'])]
class Food extends Model
{
    protected $table = 'foods';

    protected function casts(): array
    {
        return [
            'kcal' => 'integer',
            'protein_g' => 'float',
            'carbs_g' => 'float',
            'fat_g' => 'float',
        ];
    }

    /** @param  Builder<Food>  $query */
    public function scopeSearch(Builder $query, string $term): void
    {
        $term = trim($term);
        if ($term !== '') {
            $query->where('name', 'like', '%'.$term.'%');
        }
    }
}
