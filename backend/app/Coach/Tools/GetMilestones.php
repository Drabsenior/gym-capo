<?php

namespace App\Coach\Tools;

use App\Models\Milestone;
use App\Models\User;
use App\Services\MilestoneTracker;

class GetMilestones implements CoachTool
{
    use NoInput;

    public function __construct(private MilestoneTracker $tracker) {}

    public function name(): string
    {
        return 'get_milestones';
    }

    public function description(): string
    {
        return 'The user\'s milestones: open ones with where they stand and percent done, and the ones already reached with the date.';
    }

    public function label(User $user, array $input): string
    {
        return 'Checking your milestones';
    }

    public function run(User $user, array $input): array
    {
        $all = $user->milestones()->with('exercise')->orderBy('id')->get();
        $open = $all->whereNull('achieved_at')->values();
        $this->tracker->attachProgress($user, $open);

        return [
            'open' => $open->map(fn (Milestone $m) => [
                'title' => $m->title(),
                'target' => $m->target,
                'current' => $m->progress['current'],
                'percent' => $m->progress['percent'],
            ])->sortByDesc('percent')->values()->all(),
            'achieved' => $all->whereNotNull('achieved_at')->map(fn (Milestone $m) => [
                'title' => $m->title(),
                'date' => $m->achieved_at->copy()->setTimezone($user->timezone)->toDateString(),
            ])->values()->all(),
        ];
    }
}
