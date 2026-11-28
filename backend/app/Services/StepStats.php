<?php

namespace App\Services;

use App\Models\DailySteps;
use Carbon\CarbonImmutable;
use Illuminate\Support\Collection;

class StepStats
{
    /**
     * @param  Collection<int, DailySteps>  $days  the chart's days, any order
     * @param  Collection<int, DailySteps>|null  $history  a longer stretch for the streak, which can outlast the chart
     * @return array<string, mixed>
     */
    public function summary(Collection $days, int $goal, CarbonImmutable $today, ?Collection $history = null): array
    {
        $byDate = ($history ?? $days)->mapWithKeys(fn (DailySteps $d) => [$d->date->toDateString() => $d->steps]);
        $best = $days->sortByDesc('steps')->first();

        return [
            'goal' => $goal,
            'today' => $byDate->get($today->toDateString(), 0),
            'average' => $days->isEmpty() ? 0 : (int) round($days->avg('steps')),
            'days_hit_goal' => $days->where('steps', '>=', $goal)->count(),
            'streak' => $this->streak($byDate, $goal, $today),
            'best' => $best ? ['date' => $best->date->toDateString(), 'steps' => $best->steps] : null,
        ];
    }

    /**
     * Days in a row that hit the goal, ending today. Today is still in
     * progress, so if it hasn't hit the goal yet the streak counts back from
     * yesterday instead of dropping to zero at breakfast.
     *
     * @param  Collection<string, int>  $byDate
     */
    public function streak(Collection $byDate, int $goal, CarbonImmutable $today): int
    {
        $day = $byDate->get($today->toDateString(), 0) >= $goal ? $today : $today->subDay();
        $streak = 0;
        while ($byDate->get($day->toDateString(), 0) >= $goal) {
            $streak++;
            $day = $day->subDay();
        }

        return $streak;
    }
}
