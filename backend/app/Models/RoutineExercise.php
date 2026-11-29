<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['exercise_id', 'position', 'sets', 'reps', 'rest_seconds', 'note'])]
class RoutineExercise extends Model
{
    /** @return BelongsTo<Exercise, $this> */
    public function exercise(): BelongsTo
    {
        return $this->belongsTo(Exercise::class);
    }

    /** @return array<string, mixed> */
    public function present(): array
    {
        return [
            'exercise' => $this->exercise->only(['id', 'name', 'category', 'image_url']),
            'sets' => $this->sets,
            'reps' => $this->reps,
            'rest_seconds' => $this->rest_seconds,
            'note' => $this->note,
        ];
    }
}
