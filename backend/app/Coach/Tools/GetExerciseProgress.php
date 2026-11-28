<?php

namespace App\Coach\Tools;

use App\Models\Exercise;
use App\Models\User;
use App\Models\WorkoutExercise;
use App\Models\WorkoutSet;
use App\Services\ProgressionAdvisor;
use Illuminate\Support\Collection;

class GetExerciseProgress implements CoachTool
{
    /** Sessions returned, newest last. */
    public const SESSIONS = 8;

    public function __construct(private ProgressionAdvisor $advisor) {}

    public function name(): string
    {
        return 'get_exercise_progress';
    }

    public function description(): string
    {
        return 'How one exercise has gone over time: each session\'s top set, estimated one-rep max and volume, the change from the first session, and the suggested weight for next time. Pass the exercise as the user named it ("bench", "squats").';
    }

    public function inputSchema(): array
    {
        return [
            'type' => 'object',
            'properties' => ['exercise' => ['type' => 'string', 'description' => 'Exercise name or part of it']],
            'required' => ['exercise'],
            'additionalProperties' => false,
        ];
    }

    public function rules(): array
    {
        return ['exercise' => ['required', 'string', 'max:80']];
    }

    public function label(User $user, array $input): string
    {
        return 'Looking at your '.($this->resolve($user, $input['exercise'] ?? '')?->name ?? ($input['exercise'] ?? 'lifts'));
    }

    public function run(User $user, array $input): array
    {
        $exercise = $this->resolve($user, $input['exercise']);
        if ($exercise === null) {
            return [
                'found' => false,
                'asked_for' => $input['exercise'],
                'logged_exercises' => $this->loggedExercises($user)->pluck('name')->all(),
            ];
        }

        $entries = WorkoutExercise::query()
            ->where('exercise_id', $exercise->id)
            ->whereHas('workout', fn ($q) => $q->where('user_id', $user->id)->whereNotNull('finished_at'))
            ->with('sets')
            ->latest('started_at')
            ->limit(self::SESSIONS)
            ->get()
            ->reverse()
            ->values();

        $sessions = $entries->map(function (WorkoutExercise $e) use ($user) {
            $working = $e->sets->where('is_warmup', false);
            $top = $working->sortBy([['weight_kg', 'desc'], ['reps', 'desc']])->first();

            return [
                'date' => $e->started_at->copy()->setTimezone($user->timezone)->toDateString(),
                'top_set' => ['weight_kg' => (float) $top->weight_kg, 'reps' => $top->reps],
                'estimated_1rm_kg' => $this->estimatedMax((float) $top->weight_kg, $top->reps),
                'sets' => $working->count(),
                'volume_kg' => round($working->sum(fn (WorkoutSet $s) => $s->weight_kg * $s->reps), 1),
                'difficulty' => $e->difficulty?->value,
            ];
        })->filter(fn ($s) => $s['sets'] > 0)->values();

        if ($sessions->isEmpty()) {
            return ['found' => true, 'exercise' => $exercise->name, 'sessions' => []];
        }

        $first = $sessions->first();
        $latest = $sessions->last();
        $change = round($latest['top_set']['weight_kg'] - $first['top_set']['weight_kg'], 1);

        return [
            'found' => true,
            'exercise' => $exercise->name,
            'session_count' => $sessions->count(),
            'sessions' => $sessions->all(),
            'first' => $first,
            'latest' => $latest,
            'top_weight_change_kg' => $change,
            'top_weight_change_percent' => $first['top_set']['weight_kg'] > 0
                ? round($change / $first['top_set']['weight_kg'] * 100, 1)
                : null,
            'best_estimated_1rm_kg' => $sessions->max('estimated_1rm_kg'),
            'next_time' => $this->advisor->suggest($user, $exercise)['suggestion'] ?? null,
        ];
    }

    /**
     * Epley's formula: weight × (1 + reps / 30), to the nearest 0.5 kg. A
     * single rep is the max itself.
     */
    public function estimatedMax(float $weight, int $reps): float
    {
        if ($weight <= 0) {
            return 0.0;
        }
        $max = $reps <= 1 ? $weight : $weight * (1 + $reps / 30);

        return round($max * 2) / 2;
    }

    /** "bench" → the user's own Bench Press, before any other bench in the library. */
    private function resolve(?User $user, string $query): ?Exercise
    {
        $query = trim($query);
        if ($query === '' || $user === null) {
            return null;
        }
        $words = preg_split('/\s+/', mb_strtolower(rtrim($query, 's')));

        return $this->loggedExercises($user)
            ->filter(fn (Exercise $e) => collect($words)->every(fn ($w) => str_contains(mb_strtolower($e->name), $w)))
            ->sortBy(fn (Exercise $e) => mb_strlen($e->name)) // "Bench Press" before "Incline Bench Press"
            ->first();
    }

    /** @return Collection<int, Exercise> */
    private function loggedExercises(User $user)
    {
        return Exercise::query()
            ->whereIn('id', WorkoutExercise::query()
                ->select('exercise_id')
                ->whereHas('workout', fn ($q) => $q->where('user_id', $user->id)->whereNotNull('finished_at')))
            ->orderBy('name')
            ->get();
    }
}
