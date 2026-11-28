<?php

namespace App\Coach\Tools;

use App\Coach\DailyPlanner;
use App\Models\User;

class GetTodaysPlan implements CoachTool
{
    use NoInput;

    public function __construct(private DailyPlanner $planner) {}

    public function name(): string
    {
        return 'get_todays_plan';
    }

    public function description(): string
    {
        return "Today's plan, worked out in code: a training day (focus, exercises with sets, reps and suggested weights) or a rest day (steps still to walk), plus notes.";
    }

    public function label(User $user, array $input): string
    {
        return "Putting together today's plan";
    }

    public function run(User $user, array $input): array
    {
        return $this->planner->today($user);
    }
}
