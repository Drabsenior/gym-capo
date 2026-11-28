<?php

namespace App\Models;

use Database\Factories\ExerciseFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable([
    'wger_uuid',
    'name',
    'category',
    'primary_muscles',
    'secondary_muscles',
    'equipment',
    'description',
    'image_url',
    'license',
    'license_author',
])]
class Exercise extends Model
{
    /** @use HasFactory<ExerciseFactory> */
    use HasFactory;

    protected function casts(): array
    {
        return [
            'primary_muscles' => 'array',
            'secondary_muscles' => 'array',
            'equipment' => 'array',
        ];
    }

    /**
     * A query scope: `Exercise::search('bench')` reads like English and keeps
     * the LIKE logic in one place.
     *
     * @param  Builder<Exercise>  $query
     */
    public function scopeSearch(Builder $query, ?string $term): void
    {
        if ($term !== null && trim($term) !== '') {
            $query->where('name', 'like', '%'.trim($term).'%');
        }
    }

    /**
     * Every time anyone did this exercise.
     *
     * @return HasMany<WorkoutExercise, $this>
     */
    public function workoutExercises(): HasMany
    {
        return $this->hasMany(WorkoutExercise::class);
    }
}
