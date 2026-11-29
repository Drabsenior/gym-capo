<?php

namespace App\Models;

use Database\Factories\WorkoutFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasManyThrough;

#[Fillable(['name', 'routine_id', 'started_at', 'finished_at'])]
class Workout extends Model
{
    /** @use HasFactory<WorkoutFactory> */
    use HasFactory;

    protected function casts(): array
    {
        return [
            'started_at' => 'datetime',
            'finished_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    /** The routine it was started from, if any. @return BelongsTo<Routine, $this> */
    public function routine(): BelongsTo
    {
        return $this->belongsTo(Routine::class);
    }

    /** @return HasMany<WorkoutExercise, $this> */
    public function workoutExercises(): HasMany
    {
        return $this->hasMany(WorkoutExercise::class)->orderBy('position');
    }

    /**
     * Sets reached through the exercises, for totals without loading every
     * exercise first.
     *
     * @return HasManyThrough<WorkoutSet, WorkoutExercise, $this>
     */
    public function sets(): HasManyThrough
    {
        return $this->hasManyThrough(WorkoutSet::class, WorkoutExercise::class);
    }

    /** @param  Builder<Workout>  $query */
    public function scopeActive(Builder $query): void
    {
        $query->whereNull('finished_at');
    }

    public function isActive(): bool
    {
        return $this->finished_at === null;
    }

    /**
     * Totals for history cards and the finish screen. Warm-up sets don't
     * count. Computed here, in code, never by the AI.
     *
     * @return array{duration_seconds: int, exercises: int, sets: int, reps: int, volume_kg: float}
     */
    public function summary(): array
    {
        $this->loadMissing('workoutExercises.sets');
        $working = $this->workoutExercises->flatMap->sets->where('is_warmup', false);

        return [
            'duration_seconds' => (int) $this->started_at->diffInSeconds($this->finished_at ?? now()),
            'exercises' => $this->workoutExercises->count(),
            'sets' => $working->count(),
            'reps' => (int) $working->sum('reps'),
            'volume_kg' => round((float) $working->sum(fn (WorkoutSet $s) => $s->weight_kg * $s->reps), 1),
        ];
    }
}
