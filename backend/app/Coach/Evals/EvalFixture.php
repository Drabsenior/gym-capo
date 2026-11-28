<?php

namespace App\Coach\Evals;

use App\Enums\Difficulty;
use App\Enums\ExperienceLevel;
use App\Enums\Goal;
use App\Enums\MilestoneType;
use App\Enums\Sex;
use App\Enums\TrackerSource;
use App\Models\Exercise;
use App\Models\User;
use App\Services\MilestoneTracker;
use Carbon\CarbonImmutable;

/**
 * The person every eval question is asked about. Same data on every run,
 * relative to a fixed "today" (Wednesday 25 November 2026, a training day),
 * so a report from today can be compared with one from next month.
 */
class EvalFixture
{
    public const TODAY = '2026-11-25 07:00:00';

    public const TIMEZONE = 'Africa/Addis_Ababa';

    public function __construct(private MilestoneTracker $tracker) {}

    public function create(): User
    {
        $user = User::create(['name' => 'Eval Lifter', 'phone' => '+251900'.random_int(100000, 999999), 'pin' => '258036']);
        $user->forceFill(['timezone' => self::TIMEZONE])->save();
        $user->profile()->create([
            'sex' => Sex::Male,
            'birth_date' => '1990-05-01',
            'height_cm' => 178,
            'start_weight_kg' => 86,
            'target_weight_kg' => 80,
            'goal' => Goal::LoseFat,
            'experience' => ExperienceLevel::Intermediate,
            'training_days' => [1, 3, 5],
            'daily_step_goal' => 9000,
        ]);

        $today = CarbonImmutable::parse(self::TODAY, 'UTC')->setTimezone(self::TIMEZONE)->startOfDay();
        $bench = $this->exercise('Bench Press', 'Chest');
        $squat = $this->exercise('Squats', 'Legs');
        $pulldown = $this->exercise('Lat Pull Down (Straight Back)', 'Back');

        // Three weeks of Mon / Wed / Fri, rotating push, legs, pull.
        $sessions = [
            [23, $bench, [60, 60, 57.5], 8, Difficulty::Moderate],
            [21, $squat, [80, 80, 80], 6, Difficulty::Hard],
            [19, $pulldown, [45, 45, 45], 10, Difficulty::Moderate],
            [16, $bench, [62.5, 62.5, 60], 8, Difficulty::Moderate],
            [14, $squat, [85, 85, 85], 6, Difficulty::Hard],
            [12, $pulldown, [47.5, 47.5, 45], 10, Difficulty::Easy],
            [9, $bench, [65, 65, 62.5], 7, Difficulty::Hard],
            [7, $squat, [90, 87.5, 87.5], 5, Difficulty::VeryHard],
            [5, $bench, [65, 65, 65], 8, Difficulty::Moderate],
            [2, $bench, [67.5, 67.5, 65], 7, Difficulty::Hard],
        ];
        foreach ($sessions as [$daysAgo, $exercise, $weights, $reps, $felt]) {
            $start = $today->subDays($daysAgo)->setTime(7, 0)->utc();
            $workout = $user->workouts()->create([
                'name' => match ($exercise->category) {
                    'Chest' => 'Push day', 'Legs' => 'Leg day', default => 'Pull day'
                },
                'started_at' => $start,
                'finished_at' => $start->addMinutes(50),
            ]);
            $entry = $workout->workoutExercises()->create([
                'exercise_id' => $exercise->id,
                'position' => 1,
                'difficulty' => $felt,
                'started_at' => $start,
                'finished_at' => $start->addMinutes(30),
            ]);
            foreach ($weights as $i => $kg) {
                $entry->sets()->create([
                    'position' => $i + 1, 'weight_kg' => $kg, 'reps' => $reps,
                    'is_warmup' => false, 'rest_seconds' => 120, 'completed_at' => $start->addMinutes(5 + $i * 4),
                ]);
            }
        }

        // Four weeks of weigh-ins, down about 0.5 kg a week, every other day.
        for ($ago = 28; $ago >= 0; $ago -= 2) {
            $user->weighIns()->create([
                'date' => $today->subDays($ago)->toDateString(),
                'weight_kg' => round(86 - (28 - $ago) * 0.07 + (($ago % 4) ? 0.3 : -0.2), 1),
                'source' => TrackerSource::Manual,
            ]);
        }

        // Two weeks of steps.
        $steps = [7400, 9100, 10250, 6800, 12040, 9300, 9800, 5100, 9050, 11200, 8700, 9600, 9900, 4300];
        foreach ($steps as $i => $count) {
            $user->dailySteps()->create([
                'date' => $today->subDays(13 - $i)->toDateString(),
                'steps' => $count,
                'source' => TrackerSource::Health,
            ]);
        }

        // Today's food so far.
        foreach ([
            ['breakfast', 'Oats', 1, 190, 6.5],
            ['breakfast', 'Egg', 2, 144, 12.6],
            ['lunch', 'Tibs', 1, 450, 40],
            ['lunch', 'Injera', 1, 180, 6],
        ] as [$meal, $name, $servings, $kcal, $protein]) {
            $user->foodEntries()->create([
                'date' => $today->toDateString(), 'meal' => $meal, 'name' => $name,
                'servings' => $servings, 'kcal' => $kcal, 'protein_g' => $protein,
            ]);
        }

        $user->milestones()->createMany([
            ['type' => MilestoneType::Lift, 'exercise_id' => $bench->id, 'target' => 70, 'baseline' => 60],
            ['type' => MilestoneType::Workouts, 'target' => 20, 'baseline' => 0],
            ['type' => MilestoneType::BodyWeight, 'target' => 85, 'baseline' => 86],
        ]);
        $this->tracker->check($user);

        return $user->refresh();
    }

    private function exercise(string $name, string $category): Exercise
    {
        return Exercise::firstOrCreate(['name' => $name], [
            'category' => $category,
            'primary_muscles' => [],
            'secondary_muscles' => [],
            'equipment' => [],
        ]);
    }
}
