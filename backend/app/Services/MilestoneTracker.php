<?php

namespace App\Services;

use App\Enums\MilestoneType;
use App\Models\Milestone;
use App\Models\User;
use App\Models\WorkoutSet;
use Illuminate\Support\Collection;

/**
 * Measures milestones against the user's data and marks the ones reached.
 *
 * check() runs after anything that could move a milestone: a weigh-in, a
 * step sync, a finished workout. The ones it returns go back in that same
 * response, so the app can celebrate right away.
 */
class MilestoneTracker
{
    /**
     * Mark every open milestone the user has now reached.
     *
     * @return Collection<int, Milestone> the newly reached ones, with progress
     */
    public function check(User $user): Collection
    {
        $open = $user->milestones()->open()->with('exercise')->get();
        if ($open->isEmpty()) {
            return $open;
        }

        $this->attachProgress($user, $open);

        return $open->filter(fn (Milestone $m) => $m->progress['met'])
            ->each(fn (Milestone $m) => $m->update(['achieved_at' => now()]))
            ->values();
    }

    /**
     * Sets $milestone->progress on each: where the user is now and how far
     * along, 0–100.
     *
     * @param  Collection<int, Milestone>  $milestones
     */
    public function attachProgress(User $user, Collection $milestones): void
    {
        $current = $this->currentValues($user, $milestones);

        foreach ($milestones as $m) {
            $now = $m->type === MilestoneType::Lift
                ? ($current['lifts'][$m->exercise_id] ?? 0.0)
                : $current[$m->type->value];

            $m->progress = [
                'current' => round($now, 1),
                'percent' => $this->percent($m, $now),
                'met' => $this->isMet($m, $now),
            ];
        }
    }

    /** Where the user stands today, used as the baseline of a new milestone. */
    public function currentValue(User $user, MilestoneType $type, ?int $exerciseId = null): float
    {
        $probe = new Milestone(['type' => $type, 'exercise_id' => $exerciseId]);
        $current = $this->currentValues($user, collect([$probe]));

        return $type === MilestoneType::Lift ? ($current['lifts'][$exerciseId] ?? 0.0) : $current[$type->value];
    }

    private function isMet(Milestone $m, float $now): bool
    {
        if ($m->type === MilestoneType::BodyWeight) {
            return $m->goesDown() ? $now <= $m->target : $now >= $m->target;
        }

        return $now >= $m->target;
    }

    private function percent(Milestone $m, float $now): int
    {
        if ($m->type === MilestoneType::BodyWeight) {
            $distance = $m->baseline - $m->target;
            if ($distance == 0) {
                return 100;
            }
            $ratio = ($m->baseline - $now) / $distance; // works both down and up
        } else {
            $ratio = $m->target > 0 ? $now / $m->target : 1;
        }

        return (int) max(0, min(100, floor($ratio * 100)));
    }

    /**
     * One query per kind of milestone, however many milestones there are.
     *
     * @param  Collection<int, Milestone>  $milestones
     * @return array{body_weight: float, workouts: float, step_day: float, lifts: array<int, float>}
     */
    private function currentValues(User $user, Collection $milestones): array
    {
        $types = $milestones->pluck('type')->unique();
        $values = ['body_weight' => 0.0, 'workouts' => 0.0, 'step_day' => 0.0, 'lifts' => []];

        if ($types->contains(MilestoneType::BodyWeight)) {
            $latest = $user->weighIns()->latest('date')->value('weight_kg');
            $values['body_weight'] = (float) ($latest ?? $user->profile?->start_weight_kg ?? 0);
        }

        if ($types->contains(MilestoneType::Workouts)) {
            $values['workouts'] = (float) $user->workouts()->whereNotNull('finished_at')->count();
        }

        if ($types->contains(MilestoneType::StepDay)) {
            $values['step_day'] = (float) ($user->dailySteps()->max('steps') ?? 0);
        }

        $exerciseIds = $milestones->where('type', MilestoneType::Lift)->pluck('exercise_id')->filter()->unique();
        if ($exerciseIds->isNotEmpty()) {
            // Heaviest working set per exercise, in finished workouts only:
            // a set typed in by mistake mid-session shouldn't fire a milestone
            // before the user has had a chance to fix it.
            $values['lifts'] = WorkoutSet::query()
                ->join('workout_exercises', 'workout_exercises.id', '=', 'workout_sets.workout_exercise_id')
                ->join('workouts', 'workouts.id', '=', 'workout_exercises.workout_id')
                ->where('workouts.user_id', $user->id)
                ->whereNotNull('workouts.finished_at')
                ->where('workout_sets.is_warmup', false)
                ->whereIn('workout_exercises.exercise_id', $exerciseIds)
                ->groupBy('workout_exercises.exercise_id')
                ->selectRaw('workout_exercises.exercise_id, MAX(workout_sets.weight_kg) as top')
                ->pluck('top', 'exercise_id')
                ->map(fn ($top) => (float) $top)
                ->all();
        }

        return $values;
    }
}
