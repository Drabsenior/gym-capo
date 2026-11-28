<?php

namespace App\Coach;

use App\Models\Exercise;
use App\Models\User;
use App\Models\WorkoutExercise;
use App\Services\ProgressionAdvisor;
use App\Services\WeightTrend;
use Carbon\CarbonImmutable;

/**
 * Today's plan, decided in code (Principle 1). The coach explains it; it
 * doesn't invent it.
 *
 * On a training day the focus rotates push → pull → legs: whichever was
 * trained longest ago comes next. Exercises are the user's own favourites
 * for that focus, with next-session weights from the progression advisor.
 */
class DailyPlanner
{
    public const FOCUS = [
        'Push' => ['categories' => ['Chest', 'Shoulders'], 'starters' => ['Bench Press', 'Shoulder Press, Barbell', 'Dips']],
        'Pull' => ['categories' => ['Back', 'Arms'], 'starters' => ['Lat Pull Down (Straight Back)', 'Pull-ups', 'Biceps Curls With Barbell']],
        'Legs' => ['categories' => ['Legs', 'Calves'], 'starters' => ['Squats', 'Deadlifts', 'Leg Press']],
    ];

    public const EXERCISES = 3;

    public const SETS = 3;

    public function __construct(private ProgressionAdvisor $advisor, private WeightTrend $trend) {}

    /** @return array<string, mixed> */
    public function today(User $user): array
    {
        $profile = $user->profile;
        if ($profile === null) {
            return ['type' => 'no_profile'];
        }

        $today = $user->localToday();
        $plan = ['date' => $today->toDateString()];
        $stepsToday = (int) $user->dailySteps()->where('date', $today->toDateString())->value('steps');
        $goal = $profile->daily_step_goal;
        $plan['steps'] = ['today' => $stepsToday, 'goal' => $goal, 'remaining' => max(0, $goal - $stepsToday)];
        $plan['notes'] = $this->notes($user, $today);

        $doneToday = $user->workouts()
            ->whereNotNull('finished_at')
            ->whereBetween('started_at', [$today->utc(), $today->endOfDay()->utc()])
            ->latest('started_at')
            ->first();
        if ($doneToday !== null) {
            return $plan + [
                'type' => 'done',
                'headline' => 'Already trained today 🎉',
                'workout' => ['name' => $doneToday->name ?? 'Workout', 'volume_kg' => $doneToday->summary()['volume_kg']],
                'exercises' => [],
            ];
        }

        if (! in_array($today->isoWeekday(), $profile->training_days, true)) {
            return $plan + ['type' => 'rest', 'headline' => 'Rest day 😴', 'exercises' => []];
        }

        [$focus, $lastTrained] = $this->nextFocus($user);

        return $plan + [
            'type' => 'training',
            'focus' => $focus,
            'headline' => "{$focus} day 💪",
            'focus_last_trained' => $lastTrained,
            'exercises' => $this->exercises($user, $focus),
        ];
    }

    /** @return array{0: string, 1: ?string} the focus, and when it was last trained */
    private function nextFocus(User $user): array
    {
        $last = [];
        foreach (self::FOCUS as $focus => $config) {
            $last[$focus] = WorkoutExercise::query()
                ->whereHas('workout', fn ($q) => $q->where('user_id', $user->id)->whereNotNull('finished_at'))
                ->whereHas('exercise', fn ($q) => $q->whereIn('category', $config['categories']))
                ->max('started_at');
        }

        // Never trained sorts first; otherwise the oldest. Ties keep the
        // push → pull → legs order.
        $order = array_keys(self::FOCUS);
        uksort($last, fn ($a, $b) => [$last[$a] !== null, $last[$a], array_search($a, $order)]
            <=> [$last[$b] !== null, $last[$b], array_search($b, $order)]);
        $focus = array_key_first($last);

        return [$focus, $last[$focus] === null ? null : CarbonImmutable::parse($last[$focus])->setTimezone($user->timezone)->toDateString()];
    }

    /** @return list<array<string, mixed>> */
    private function exercises(User $user, string $focus): array
    {
        $config = self::FOCUS[$focus];

        // The user's most-done exercises for this focus…
        $favourites = Exercise::query()
            ->whereIn('category', $config['categories'])
            ->withCount(['workoutExercises as times' => fn ($q) => $q->whereHas(
                'workout',
                fn ($w) => $w->where('user_id', $user->id)->whereNotNull('finished_at'),
            )])
            ->having('times', '>', 0)
            ->orderByDesc('times')
            ->orderBy('name')
            ->limit(self::EXERCISES)
            ->get();

        // …topped up with classics if they haven't done enough yet.
        $starters = Exercise::query()
            ->whereIn('name', $config['starters'])
            ->whereNotIn('id', $favourites->pluck('id'))
            ->get()
            ->sortBy(fn (Exercise $e) => array_search($e->name, $config['starters']));

        return $favourites->concat($starters)->take(self::EXERCISES)->map(function (Exercise $e) use ($user) {
            $advice = $this->advisor->suggest($user, $e);

            return [
                'exercise_id' => $e->id,
                'name' => $e->name,
                'sets' => self::SETS,
                'reps' => $advice['suggestion']['reps'] ?? 10,
                'weight_kg' => $advice['suggestion']['weight_kg'] ?? null,
                'reason' => $advice['suggestion']['reason'] ?? 'New one! Start light and find a weight you can do 10 times with good form.',
            ];
        })->values()->all();
    }

    /** @return list<string> */
    private function notes(User $user, CarbonImmutable $today): array
    {
        $entries = $user->weighIns()->where('date', '>=', $today->subDays(35)->toDateString())->orderBy('date')->get();
        $pace = $this->trend->summary(
            $this->trend->points($entries),
            (float) $user->profile->start_weight_kg,
            $user->profile->target_weight_kg === null ? null : (float) $user->profile->target_weight_kg,
            $today,
        )['pace'];

        return array_values(array_filter([
            $pace === 'too_fast' ? 'Weight is dropping faster than 1% a week. Eat a bit more on training days.' : null,
            $entries->isEmpty() || $entries->last()->date->lt($today->subDays(7)) ? 'No weigh-in this week. A quick one helps the trend.' : null,
        ]));
    }
}
