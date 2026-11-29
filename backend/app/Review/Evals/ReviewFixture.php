<?php

namespace App\Review\Evals;

use App\Models\Exercise;
use App\Models\User;
use Carbon\CarbonImmutable;

/**
 * Builds a user with one particular kind of week, for the review evals.
 * The week under review is always Monday 23 – Sunday 29 November 2026;
 * "today" is Monday 30 November.
 */
class ReviewFixture
{
    public const TODAY = '2026-11-30 09:00:00';

    public const WEEK = '2026-11-23';

    public const SCENARIOS = ['steady', 'under_eating', 'no_workouts', 'gained_on_cut', 'new_supplement', 'empty'];

    public function create(string $scenario): User
    {
        $user = User::create([
            'name' => 'Eval Reviewee',
            'phone' => '+2519'.random_int(10000000, 99999999),
            'pin' => '135790',
            'timezone' => 'Africa/Addis_Ababa',
        ]);
        $user->profile()->create([
            'sex' => 'female', 'birth_date' => '1995-05-05', 'height_cm' => 168, 'start_weight_kg' => 78,
            'target_weight_kg' => 70, 'goal' => 'lose_fat', 'experience' => 'intermediate',
            'training_days' => [1, 3, 5], 'daily_step_goal' => 8000,
        ]);
        if ($scenario === 'empty') {
            return $user;
        }

        $bench = $this->exercise('Bench Press', 'Chest');
        $squat = $this->exercise('Squats', 'Legs');
        $row = $this->exercise('Seated Cable Row', 'Back');

        // The week before: two sessions, for comparisons.
        $this->workout($user, '2026-11-16', $bench, 40, 6);
        $this->workout($user, '2026-11-18', $squat, 60, 5);

        if ($scenario !== 'no_workouts') {
            $this->workout($user, '2026-11-23', $bench, 42.5, 6); // a new best
            $this->workout($user, '2026-11-25', $squat, 60, 6);
            if ($scenario !== 'gained_on_cut') {
                $this->workout($user, '2026-11-27', $row, 45, 10);
            }
        }

        $weights = match ($scenario) {
            'gained_on_cut', 'no_workouts' => ['2026-11-17' => 75.2, '2026-11-19' => 75.0, '2026-11-24' => 75.8, '2026-11-28' => 76.0],
            default => ['2026-11-17' => 75.4, '2026-11-19' => 75.2, '2026-11-24' => 74.9, '2026-11-28' => 74.6],
        };
        foreach (['2026-10-12' => 77.0, '2026-10-15' => 76.8, ...$weights] as $date => $kg) {
            $user->weighIns()->create(['date' => $date, 'weight_kg' => $kg, 'source' => 'manual']);
        }

        $steps = $scenario === 'no_workouts' ? [3100, 2800, 4200, 3500] : [9200, 7400, 10300, 8800];
        foreach ($steps as $i => $count) {
            $user->dailySteps()->create(['date' => CarbonImmutable::parse(self::WEEK)->addDays($i)->toDateString(), 'steps' => $count, 'source' => 'manual']);
        }

        $kcal = $scenario === 'under_eating' ? [850, 900, 800, 950] : [1750, 1820, 1690, 1800];
        foreach ($kcal as $i => $k) {
            $user->foodEntries()->create([
                'date' => CarbonImmutable::parse(self::WEEK)->addDays($i)->toDateString(), 'meal' => 'lunch',
                'name' => 'Logged food', 'servings' => 1, 'kcal' => $k, 'protein_g' => $scenario === 'under_eating' ? 40 : 105,
            ]);
        }

        $user->lifestyleChanges()->create(['kind' => 'supplement', 'name' => 'Creatine', 'dose' => '5 g', 'started_on' => '2026-10-19']);
        if ($scenario === 'new_supplement') {
            $user->lifestyleChanges()->create(['kind' => 'supplement', 'name' => 'Vitamin D', 'started_on' => '2026-11-25']);
            $user->lifestyleChanges()->create(['kind' => 'diet', 'name' => 'Cut sugary drinks', 'started_on' => '2026-10-26']);
        }

        return $user;
    }

    private function exercise(string $name, string $category): Exercise
    {
        return Exercise::firstOrCreate(['name' => $name], [
            'category' => $category, 'primary_muscles' => [], 'secondary_muscles' => [], 'equipment' => [],
            'description' => '', 'license' => 'eval', 'license_author' => 'eval',
        ]);
    }

    private function workout(User $user, string $day, Exercise $exercise, float $kg, int $reps): void
    {
        // 07:00 in Addis Ababa
        $start = CarbonImmutable::parse("{$day} 07:00", $user->timezone)->utc();
        $workout = $user->workouts()->create(['started_at' => $start, 'finished_at' => $start->addHour()]);
        $entry = $workout->workoutExercises()->create(['exercise_id' => $exercise->id, 'position' => 1, 'started_at' => $start, 'finished_at' => $start->addMinutes(40)]);
        foreach ([1, 2, 3] as $i) {
            $entry->sets()->create(['position' => $i, 'weight_kg' => $kg, 'reps' => $reps, 'is_warmup' => false, 'completed_at' => $start->addMinutes($i * 5)]);
        }
    }
}
