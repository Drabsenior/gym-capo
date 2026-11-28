<?php

namespace App\Coach\Tools;

use App\Models\User;
use App\Models\Workout;
use App\Models\WorkoutExercise;

class GetRecentWorkouts implements CoachTool
{
    public function name(): string
    {
        return 'get_recent_workouts';
    }

    public function description(): string
    {
        return 'Finished workouts in the last N days (default 14): date, name, duration, each exercise with working sets, top weight and how hard it felt, and total volume.';
    }

    public function inputSchema(): array
    {
        return [
            'type' => 'object',
            'properties' => ['days' => ['type' => 'integer', 'minimum' => 1, 'maximum' => 90]],
            'additionalProperties' => false,
        ];
    }

    public function rules(): array
    {
        return ['days' => ['sometimes', 'integer', 'between:1,90']];
    }

    public function label(User $user, array $input): string
    {
        return 'Checking your recent workouts';
    }

    public function run(User $user, array $input): array
    {
        $days = (int) ($input['days'] ?? 14);
        $since = $user->localToday()->subDays($days - 1);

        $workouts = $user->workouts()
            ->whereNotNull('finished_at')
            ->where('started_at', '>=', $since->utc())
            ->with('workoutExercises.exercise', 'workoutExercises.sets')
            ->latest('started_at')
            ->get();

        return [
            'days' => $days,
            'count' => $workouts->count(),
            'total_volume_kg' => round($workouts->sum(fn (Workout $w) => $w->summary()['volume_kg']), 1),
            'workouts' => $workouts->map(fn (Workout $w) => [
                'date' => $w->started_at->copy()->setTimezone($user->timezone)->toDateString(),
                'name' => $w->name ?? 'Workout',
                'duration_min' => intdiv($w->summary()['duration_seconds'], 60),
                'volume_kg' => $w->summary()['volume_kg'],
                'exercises' => $w->workoutExercises->map(function (WorkoutExercise $e) {
                    $working = $e->sets->where('is_warmup', false);

                    return [
                        'name' => $e->exercise->name,
                        'sets' => $working->count(),
                        'top_kg' => (float) $working->max('weight_kg'),
                        'difficulty' => $e->difficulty?->value,
                    ];
                })->all(),
            ])->all(),
        ];
    }
}
