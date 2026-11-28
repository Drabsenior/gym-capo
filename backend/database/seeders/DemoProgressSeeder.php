<?php

namespace Database\Seeders;

use App\Enums\ChangeKind;
use App\Enums\Difficulty;
use App\Enums\MilestoneType;
use App\Enums\TrackerSource;
use App\Models\Exercise;
use App\Models\Food;
use App\Models\User;
use App\Services\MilestoneTracker;
use Illuminate\Database\Seeder;

/**
 * Two months of believable history for the demo account, so the charts,
 * calendar and milestones have something to show on a fresh install:
 *
 *   sail artisan db:seed --class=DemoProgressSeeder
 *
 * Safe to run again: days that already have data are left alone.
 */
class DemoProgressSeeder extends Seeder
{
    public const DAYS = 60;

    public function run(MilestoneTracker $tracker): void
    {
        $user = User::where('phone', DatabaseSeeder::DEMO_PHONE)->with('profile')->first();
        if ($user?->profile === null) {
            $this->command?->warn('Run the DatabaseSeeder first: no demo user with a profile.');

            return;
        }

        mt_srand(42); // the same "random" history every time
        $profile = $user->profile;
        $today = $user->localToday();
        $start = (float) $profile->start_weight_kg;
        $profile->update(['target_weight_kg' => $profile->target_weight_kg ?? $start - 6]);

        for ($ago = self::DAYS; $ago >= 0; $ago--) {
            $date = $today->subDays($ago)->toDateString();

            // Weighs in most mornings, losing ~0.4 kg a week with daily noise.
            if (mt_rand(1, 10) <= 7) {
                $user->weighIns()->firstOrCreate(['date' => $date], [
                    'weight_kg' => round($start - (self::DAYS - $ago) * 0.06 + mt_rand(-5, 5) / 10, 1),
                    'source' => TrackerSource::Manual,
                ]);
            }

            $steps = $ago === 0 ? mt_rand(2500, 5000) : mt_rand(3500, 13500);
            $user->dailySteps()->firstOrCreate(['date' => $date], ['steps' => $steps, 'source' => TrackerSource::Health]);
        }

        $this->workouts($user, $today);
        $this->milestones($user, $tracker);
        $this->foodAndChanges($user, $today);

        $this->command?->info('Demo progress: '.self::DAYS.' days of weight, steps and workouts.');
    }

    /** A push / pull / legs rotation on the planned training days of the last four weeks. */
    private function workouts(User $user, $today): void
    {
        $plan = [
            'Push day' => ['Bench Press' => 50, 'Shoulder Press, Barbell' => 30],
            'Pull day' => ['Lat Pull Down (Straight Back)' => 40, 'Pull-ups' => 0],
            'Leg day' => ['Squats' => 60, 'Deadlifts' => 70],
        ];
        $exercises = Exercise::whereIn('name', collect($plan)->flatMap(fn ($e) => array_keys($e)))->get()->keyBy('name');
        if ($exercises->isEmpty()) {
            $this->command?->warn('No exercises yet: run `sail artisan exercises:import-wger` for demo workouts.');

            return;
        }

        $session = 0;
        for ($ago = 28; $ago >= 1; $ago--) {
            $day = $today->subDays($ago);
            if (! in_array($day->isoWeekday(), $user->profile->training_days, true)) {
                continue;
            }
            $startedAt = $day->setTime(7, 0)->utc();
            if ($user->workouts()->whereBetween('started_at', [$startedAt->startOfDay(), $startedAt->endOfDay()])->exists()) {
                continue;
            }

            $name = array_keys($plan)[$session % 3];
            $week = intdiv(28 - $ago, 7); // a little heavier every week
            $workout = $user->workouts()->create([
                'name' => $name,
                'started_at' => $startedAt,
                'finished_at' => $startedAt->addMinutes(mt_rand(45, 70)),
            ]);

            $position = 0;
            foreach ($plan[$name] as $exerciseName => $baseKg) {
                $exercise = $exercises->get($exerciseName);
                if ($exercise === null) {
                    continue;
                }
                $entry = $workout->workoutExercises()->create([
                    'exercise_id' => $exercise->id,
                    'position' => ++$position,
                    'difficulty' => collect(Difficulty::cases())->random(),
                    'started_at' => $startedAt->addMinutes($position * 20 - 20),
                    'finished_at' => $startedAt->addMinutes($position * 20),
                ]);
                for ($set = 1; $set <= 3; $set++) {
                    $entry->sets()->create([
                        'position' => $set,
                        'weight_kg' => $baseKg > 0 ? $baseKg + $week * 2.5 : 0,
                        'reps' => $baseKg > 0 ? 8 - ($set === 3 ? 1 : 0) : 6 + $week,
                        'is_warmup' => false,
                        'rest_seconds' => 90,
                        'completed_at' => $startedAt->addMinutes($position * 20 - 20 + $set * 4),
                    ]);
                }
            }
            $session++;
        }
    }

    /** Today's breakfast and lunch, plus a supplement and a diet change to look at. */
    private function foodAndChanges(User $user, $today): void
    {
        if ($user->foodEntries()->where('date', $today->toDateString())->doesntExist()) {
            foreach ([['breakfast', 'Chechebsa', 1], ['breakfast', 'Macchiato', 1], ['lunch', 'Shiro wat', 1], ['lunch', 'Injera', 2]] as [$meal, $name, $servings]) {
                $food = Food::where('name', $name)->first();
                if ($food === null) {
                    continue;
                }
                $user->foodEntries()->create([
                    'date' => $today->toDateString(), 'meal' => $meal, 'food_id' => $food->id, 'name' => $food->name,
                    'servings' => $servings, 'kcal' => $food->kcal * $servings, 'protein_g' => $food->protein_g * $servings,
                    'carbs_g' => $food->carbs_g * $servings, 'fat_g' => $food->fat_g * $servings,
                ]);
            }
        }

        if ($user->lifestyleChanges()->doesntExist()) {
            $user->lifestyleChanges()->createMany([
                ['kind' => ChangeKind::Supplement, 'name' => 'Creatine', 'dose' => '5 g a day', 'started_on' => $today->subDays(40)],
                ['kind' => ChangeKind::Diet, 'name' => 'Cut sugary drinks', 'started_on' => $today->subDays(21)],
                ['kind' => ChangeKind::Supplement, 'name' => 'Vitamin D', 'dose' => '1,000 IU', 'started_on' => $today->subDays(90), 'stopped_on' => $today->subDays(50)],
            ]);
        }
    }

    private function milestones(User $user, MilestoneTracker $tracker): void
    {
        if ($user->milestones()->exists()) {
            return;
        }

        $start = (float) $user->profile->start_weight_kg;
        $user->milestones()->createMany([
            ['type' => MilestoneType::BodyWeight, 'target' => $start - 2, 'baseline' => $start],
            ['type' => MilestoneType::BodyWeight, 'target' => (float) $user->profile->target_weight_kg, 'baseline' => $start],
            ['type' => MilestoneType::Workouts, 'target' => 25, 'baseline' => 0],
            ['type' => MilestoneType::StepDay, 'target' => 15000, 'baseline' => 0],
        ]);
        if ($bench = Exercise::where('name', 'Bench Press')->first()) {
            $user->milestones()->create(['type' => MilestoneType::Lift, 'exercise_id' => $bench->id, 'target' => 60, 'baseline' => 50]);
        }

        // Mark what the history above already reached, quietly.
        $tracker->check($user);
    }
}
