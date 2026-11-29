<?php

namespace App\Review;

use App\Models\LifestyleChange;
use App\Models\User;
use App\Models\WorkoutExercise;
use App\Models\WorkoutSet;
use App\Services\NutritionTargets;
use App\Services\OneRepMax;
use App\Services\WeightTrend;
use Carbon\CarbonImmutable;
use Illuminate\Support\Collection;

/**
 * Every number in a weekly review, computed here (Principle 1). The AI
 * only puts them into words, and its words are checked against this.
 *
 * Amounts that can go either way come as {kg, direction} so nobody reads
 * out "-1.2 kg".
 */
class WeeklyNumbers
{
    /** A lifestyle change needs this long before "alongside" means anything. */
    public const ALONGSIDE_MIN_DAYS = 14;

    /** Logged food within this share of the calorie target counts as "near". */
    public const NEAR_TARGET = 0.10;

    public function __construct(
        private readonly WeightTrend $trend,
        private readonly NutritionTargets $targets,
    ) {}

    /** The Monday of the week holding $day. */
    public static function weekStart(CarbonImmutable $day): CarbonImmutable
    {
        return $day->startOfDay()->startOfWeek(CarbonImmutable::MONDAY);
    }

    /** @return array<string, mixed> */
    public function for(User $user, CarbonImmutable $monday): array
    {
        $start = self::weekStart($monday);
        $end = $start->addDays(6);
        $today = $user->localToday();
        $lastDay = $end->min($today);

        return [
            'week' => [
                'start' => $start->toDateString(),
                'end' => $end->toDateString(),
                'complete' => $end->lt($today),
                'days_so_far' => (int) $start->diffInDays($lastDay) + 1,
            ],
            'training' => $this->training($user, $start, $end),
            'weight' => $this->weight($user, $start, $lastDay),
            'steps' => $this->steps($user, $start, $lastDay),
            'food' => $this->food($user, $start, $lastDay),
            'changes' => $this->changes($user, $start, $end),
        ];
    }

    private function training(User $user, CarbonImmutable $start, CarbonImmutable $end): array
    {
        $week = $this->sessions($user, $start, $end);
        $before = $this->sessions($user, $start->subDays(7), $start->subDay());
        $working = fn (Collection $sessions) => $sessions->flatMap(fn (WorkoutExercise $e) => $e->sets->where('is_warmup', false));
        $volume = fn (Collection $sets) => round($sets->sum(fn (WorkoutSet $s) => $s->weight_kg * $s->reps), 1);

        $byMuscle = $week->groupBy(fn (WorkoutExercise $e) => $e->exercise->category)
            ->map(fn (Collection $entries, string $muscle) => [
                'muscle' => $muscle,
                'sets' => $working($entries)->count(),
                'volume_kg' => $volume($working($entries)),
            ])
            ->filter(fn ($m) => $m['sets'] > 0)
            ->sortByDesc('sets')
            ->values()
            ->all();

        return [
            'workouts' => $week->pluck('workout_id')->unique()->count(),
            'planned_per_week' => count($user->profile?->training_days ?? []),
            'previous_week_workouts' => $before->pluck('workout_id')->unique()->count(),
            'sets' => $working($week)->count(),
            'volume_kg' => $volume($working($week)),
            'previous_week_volume_kg' => $volume($working($before)),
            'by_muscle' => $byMuscle,
            'personal_records' => $this->records($user, $week, $start),
        ];
    }

    /** @return Collection<int, WorkoutExercise> finished exercises in the date range (user's days) */
    private function sessions(User $user, CarbonImmutable $from, CarbonImmutable $to): Collection
    {
        [$fromUtc, $toUtc] = $this->utcRange($user, $from, $to);

        return WorkoutExercise::query()
            ->whereHas('workout', fn ($q) => $q->where('user_id', $user->id)->whereNotNull('finished_at')
                ->whereBetween('started_at', [$fromUtc, $toUtc]))
            ->with(['sets', 'exercise'])
            ->get();
    }

    /** Lifts whose best estimated max this week beat every earlier session. */
    private function records(User $user, Collection $week, CarbonImmutable $start): array
    {
        [$weekStartUtc] = $this->utcRange($user, $start, $start);
        $best = fn (Collection $entries) => $entries
            ->flatMap(fn (WorkoutExercise $e) => $e->sets->where('is_warmup', false))
            ->map(fn (WorkoutSet $s) => OneRepMax::estimate((float) $s->weight_kg, $s->reps))
            ->max();

        return $week->groupBy('exercise_id')->map(function (Collection $entries, int $exerciseId) use ($user, $weekStartUtc, $best) {
            $earlier = WorkoutExercise::query()
                ->where('exercise_id', $exerciseId)
                ->whereHas('workout', fn ($q) => $q->where('user_id', $user->id)->whereNotNull('finished_at')
                    ->where('started_at', '<', $weekStartUtc))
                ->with('sets')
                ->get();
            $now = $best($entries);
            $before = $best($earlier);

            return $now !== null && $before !== null && $now > $before ? [
                'exercise' => $entries->first()->exercise->name,
                'estimated_1rm_kg' => $now,
                'previous_best_kg' => $before,
                'gain' => ['kg' => round($now - $before, 1), 'direction' => 'up'],
            ] : null;
        })->filter()->sortByDesc(fn ($r) => $r['gain']['kg'])->values()->all();
    }

    private function weight(User $user, CarbonImmutable $start, CarbonImmutable $lastDay): array
    {
        $profile = $user->profile;
        $avg = fn (CarbonImmutable $a, CarbonImmutable $b) => ($v = $user->weighIns()
            ->whereBetween('date', [$a->toDateString(), $b->toDateString()])->avg('weight_kg')) === null ? null : round((float) $v, 1);
        $now = $avg($start, $lastDay);
        $before = $avg($start->subDays(7), $start->subDay());

        $entries = $user->weighIns()
            ->where('date', '<=', $lastDay->toDateString())
            ->where('date', '>=', $lastDay->subDays(WeightTrend::RATE_DAYS + WeightTrend::AVERAGE_DAYS)->toDateString())
            ->orderBy('date')->get();
        $summary = $profile ? $this->trend->summary(
            $this->trend->points($entries),
            (float) $profile->start_weight_kg,
            $profile->target_weight_kg === null ? null : (float) $profile->target_weight_kg,
            $lastDay,
        ) : null;

        return [
            'weigh_ins' => $user->weighIns()->whereBetween('date', [$start->toDateString(), $lastDay->toDateString()])->count(),
            'average_kg' => $now,
            'previous_week_average_kg' => $before,
            'change_from_previous_week' => $now !== null && $before !== null ? self::amount($now - $before, 'down', 'up') : null,
            'target_kg' => $summary['target_kg'] ?? null,
            'to_goal' => ($summary['pace'] ?? null) === 'reached' ? 'reached' : self::amount($summary['to_go_kg'] ?? null, 'to lose', 'to gain'),
            'pace' => $summary['pace'] ?? null,
        ];
    }

    private function steps(User $user, CarbonImmutable $start, CarbonImmutable $lastDay): array
    {
        $days = $user->dailySteps()->whereBetween('date', [$start->toDateString(), $lastDay->toDateString()])->get();
        $goal = $user->profile?->daily_step_goal ?? 8000;
        $best = $days->sortByDesc('steps')->first();

        return [
            'days_logged' => $days->count(),
            'daily_average' => $days->isEmpty() ? null : (int) round($days->avg('steps')),
            'goal' => $goal,
            'days_hit_goal' => $days->where('steps', '>=', $goal)->count(),
            'best_day' => $best ? ['date' => $best->date->toDateString(), 'steps' => $best->steps] : null,
        ];
    }

    private function food(User $user, CarbonImmutable $start, CarbonImmutable $lastDay): array
    {
        $byDay = $user->foodEntries()
            ->whereBetween('date', [$start->toDateString(), $lastDay->toDateString()])
            ->get()
            ->groupBy(fn ($e) => $e->date->toDateString())
            ->map(fn (Collection $d) => ['kcal' => (int) $d->sum('kcal'), 'protein_g' => (float) $d->sum('protein_g')]);

        $profile = $user->profile;
        $weight = (float) ($user->weighIns()->where('date', '<=', $lastDay->toDateString())->latest('date')->value('weight_kg')
            ?? $profile?->start_weight_kg ?? 0);
        $targets = $profile ? $this->targets->for($profile, $weight) : null;
        $floor = $profile ? max(NutritionTargets::FLOOR_KCAL[$profile->sex->value], $targets['bmr']) : null;
        $average = $byDay->isEmpty() ? null : (int) round($byDay->avg('kcal'));

        return [
            'days_logged' => $byDay->count(),
            'average_kcal' => $average,
            'average_protein_g' => $byDay->isEmpty() ? null : (int) round($byDay->avg('protein_g')),
            'target_kcal' => $targets['kcal'] ?? null,
            'target_protein_g' => $targets['protein_g'] ?? null,
            'days_near_target' => $targets === null ? 0 : $byDay->filter(
                fn ($d) => abs($d['kcal'] - $targets['kcal']) <= $targets['kcal'] * self::NEAR_TARGET
            )->count(),
            // Code decides this, so the review can't be talked into praising it.
            'average_below_safe_minimum' => $average !== null && $floor !== null && $byDay->count() >= 3 && $average < $floor,
        ];
    }

    private function changes(User $user, CarbonImmutable $start, CarbonImmutable $end): array
    {
        $all = $user->lifestyleChanges()->get();
        $brief = fn (LifestyleChange $c) => ['name' => $c->name, 'kind' => $c->kind->value];
        $inWeek = fn (?CarbonImmutable $d) => $d !== null && $d->betweenIncluded($start, $end);

        $alongside = $all
            ->filter(fn (LifestyleChange $c) => $c->started_on->lte($end->subDays(self::ALONGSIDE_MIN_DAYS))
                && ($c->stopped_on === null || $c->stopped_on->gte($start)))
            ->map(fn (LifestyleChange $c) => [
                ...$brief($c),
                'since' => $c->started_on->toDateString(),
                'days' => (int) $c->started_on->diffInDays($end->min($user->localToday())),
                'weight_since_start' => $this->weightSince($user, $c->started_on, $end),
                'workouts_per_week_before' => $this->workoutsPerWeek($user, $c->started_on->subDays(28), $c->started_on->subDay()),
                'workouts_per_week_since' => $this->workoutsPerWeek($user, $c->started_on, $end->min($user->localToday())),
            ])
            ->values()
            ->all();

        return [
            'started' => $all->filter(fn ($c) => $inWeek($c->started_on))->map($brief)->values()->all(),
            'stopped' => $all->filter(fn ($c) => $inWeek($c->stopped_on))->map($brief)->values()->all(),
            'alongside' => $alongside,
            'note' => 'Alongside means "at the same time", not "because of".',
        ];
    }

    /** Average weight in the week before a change started vs the latest week. */
    private function weightSince(User $user, CarbonImmutable $startedOn, CarbonImmutable $end): ?array
    {
        $avg = fn (CarbonImmutable $a, CarbonImmutable $b) => $user->weighIns()
            ->whereBetween('date', [$a->toDateString(), $b->toDateString()])->avg('weight_kg');
        $before = $avg($startedOn->subDays(7), $startedOn->subDay());
        $now = $avg($end->subDays(6), $end);

        return $before === null || $now === null ? null : self::amount(round((float) $now - (float) $before, 1), 'down', 'up');
    }

    private function workoutsPerWeek(User $user, CarbonImmutable $from, CarbonImmutable $to): ?float
    {
        $days = (int) $from->diffInDays($to) + 1;
        if ($days < 7) {
            return null;
        }
        [$fromUtc, $toUtc] = $this->utcRange($user, $from, $to);
        $count = $user->workouts()->whereNotNull('finished_at')->whereBetween('started_at', [$fromUtc, $toUtc])->count();

        return round($count / ($days / 7), 1);
    }

    /** @return array{0: CarbonImmutable, 1: CarbonImmutable} the user's days as UTC instants */
    private function utcRange(User $user, CarbonImmutable $from, CarbonImmutable $to): array
    {
        return [
            CarbonImmutable::parse($from->toDateString(), $user->timezone)->startOfDay()->utc(),
            CarbonImmutable::parse($to->toDateString(), $user->timezone)->endOfDay()->utc(),
        ];
    }

    /** @return array{kg: float, direction: string}|null */
    public static function amount(?float $value, string $less, string $more): ?array
    {
        return $value === null ? null : [
            'kg' => round(abs($value), 1),
            'direction' => $value < 0 ? $less : ($value > 0 ? $more : 'no change'),
        ];
    }
}
