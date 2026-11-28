<?php

namespace App\Coach\Tools;

use App\Models\User;
use App\Services\StepStats;

class GetStepsSummary implements CoachTool
{
    use NoInput;

    public function __construct(private StepStats $stats) {}

    public function name(): string
    {
        return 'get_steps_summary';
    }

    public function description(): string
    {
        return 'Steps over the last 14 days: today\'s count, the daily goal, the average, how many days hit the goal, the current streak and the best day.';
    }

    public function label(User $user, array $input): string
    {
        return 'Counting your steps';
    }

    public function run(User $user, array $input): array
    {
        $today = $user->localToday();
        $days = $user->dailySteps()->where('date', '>=', $today->subDays(13)->toDateString())->get();
        $history = $user->dailySteps()->where('date', '>=', $today->subDays(365)->toDateString())->get();

        return ['days' => 14] + $this->stats->summary($days, $user->profile?->daily_step_goal ?? 8000, $today, $history);
    }
}
