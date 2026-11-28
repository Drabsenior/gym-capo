<?php

namespace App\Services;

use App\Enums\Difficulty;
use App\Models\Exercise;
use App\Models\User;
use App\Models\WorkoutExercise;
use App\Models\WorkoutSet;

/**
 * Suggests the next weight for an exercise from the last time it was done
 * and how hard it felt (progressive overload).
 *
 * Plain rules in code, not an AI guess, so the numbers are predictable and
 * testable. The AI coach (Phase 4) will explain these numbers, not invent
 * them.
 */
class ProgressionAdvisor
{
    /**
     * @return array{
     *     last: array{date: string, difficulty: ?string, sets: list<array{weight_kg: float, reps: int}>},
     *     suggestion: array{weight_kg: float, reps: int, reason: string}
     * }|null  null when the user has never done this exercise.
     */
    public function suggest(User $user, Exercise $exercise, ?int $exceptWorkoutId = null): ?array
    {
        $last = WorkoutExercise::query()
            ->where('exercise_id', $exercise->id)
            ->whereHas('workout', fn ($q) => $q->where('user_id', $user->id))
            ->whereHas('sets', fn ($q) => $q->where('is_warmup', false))
            ->when($exceptWorkoutId, fn ($q) => $q->where('workout_id', '!=', $exceptWorkoutId))
            ->latest('started_at')
            ->with('sets')
            ->first();

        if ($last === null) {
            return null;
        }

        $working = $last->sets->where('is_warmup', false)->values();

        return [
            'last' => [
                'date' => $last->started_at->toDateString(),
                'difficulty' => $last->difficulty?->value,
                'sets' => $working->map(fn (WorkoutSet $s) => [
                    'weight_kg' => $s->weight_kg,
                    'reps' => $s->reps,
                ])->all(),
            ],
            'suggestion' => $this->next(
                topWeight: (float) $working->max('weight_kg'),
                reps: (int) $working->where('weight_kg', $working->max('weight_kg'))->max('reps'),
                difficulty: $last->difficulty,
            ),
        ];
    }

    /** @return array{weight_kg: float, reps: int, reason: string} */
    public function next(float $topWeight, int $reps, ?Difficulty $difficulty): array
    {
        // Bodyweight moves: progress with reps instead of kilos.
        if ($topWeight <= 0) {
            [$extra, $reason] = match ($difficulty) {
                Difficulty::Easy => [3, 'Too easy last time. Three more reps.'],
                Difficulty::Moderate => [2, 'Solid last time. Two more reps.'],
                Difficulty::VeryHard => [-2, 'That fought back. Two fewer reps, better form.'],
                default => [0, 'Match last time and see how it feels.'],
            };

            return ['weight_kg' => 0.0, 'reps' => max(1, $reps + $extra), 'reason' => $reason];
        }

        // Smaller jumps for light weights (dumbbells, cables).
        $step = $topWeight < 20 ? 1.0 : 2.5;

        [$weight, $reason] = match ($difficulty) {
            Difficulty::Easy => [$topWeight + 2 * $step, 'Felt easy last time. Time to add some plates.'],
            Difficulty::Moderate => [$topWeight + $step, 'Solid last time. A small step up.'],
            Difficulty::Hard => [$topWeight, 'That was a grind. Same weight, cleaner reps.'],
            Difficulty::VeryHard => [$this->deload($topWeight, $step), 'Last time fought back. Drop 10% and own it.'],
            null => [$topWeight, 'Match last time and see how it feels.'],
        };

        return ['weight_kg' => (float) $weight, 'reps' => $reps, 'reason' => $reason];
    }

    /** About 10% lighter: always actually lighter, but never zero. */
    private function deload(float $top, float $step): float
    {
        $lighter = $this->roundTo($top * 0.9, $step);
        if ($lighter >= $top) {
            $lighter = $top - $step;
        }

        return max($lighter, min($top, $step));
    }

    private function roundTo(float $value, float $step): float
    {
        return round($value / $step) * $step;
    }
}
