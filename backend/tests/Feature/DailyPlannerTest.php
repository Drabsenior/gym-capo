<?php

namespace Tests\Feature;

use App\Coach\DailyPlanner;
use App\Models\DailySteps;
use App\Models\Exercise;
use App\Models\Profile;
use App\Models\User;
use App\Models\Workout;
use App\Models\WorkoutExercise;
use App\Models\WorkoutSet;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class DailyPlannerTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->user = User::factory()->create();
        Profile::factory()->for($this->user)->create(['training_days' => [1, 3, 5], 'daily_step_goal' => 8000]);
        foreach (['Bench Press' => 'Chest', 'Squats' => 'Legs', 'Pull-ups' => 'Back', 'Dips' => 'Chest'] as $name => $category) {
            Exercise::factory()->create(['name' => $name, 'category' => $category]);
        }
    }

    private function trained(string $exercise, string $when, float $kg = 60): void
    {
        $workout = Workout::factory()->for($this->user)->create(['started_at' => $when, 'finished_at' => now()->parse($when)->addHour()]);
        $entry = WorkoutExercise::factory()->for($workout)->create([
            'exercise_id' => Exercise::where('name', $exercise)->value('id'),
            'started_at' => $when,
        ]);
        WorkoutSet::factory()->for($entry, 'workoutExercise')->create(['weight_kg' => $kg, 'reps' => 8]);
    }

    public function test_a_training_day_picks_the_focus_trained_longest_ago(): void
    {
        $this->travelTo('2026-11-25 06:00:00'); // Wednesday
        $this->trained('Bench Press', '2026-11-23 06:00:00'); // push: Monday
        $this->trained('Squats', '2026-11-20 06:00:00');      // legs: last Friday
        $this->trained('Pull-ups', '2026-11-18 06:00:00');    // pull: a week ago

        $plan = app(DailyPlanner::class)->today($this->user);

        $this->assertSame('training', $plan['type']);
        $this->assertSame('Pull', $plan['focus']);
        $this->assertSame('2026-11-18', $plan['focus_last_trained']);
        $this->assertSame('Pull-ups', $plan['exercises'][0]['name']);
        $this->assertSame(3, $plan['exercises'][0]['sets']);
    }

    public function test_a_focus_never_trained_comes_first_with_starter_exercises(): void
    {
        $this->travelTo('2026-11-25 06:00:00');
        $this->trained('Squats', '2026-11-23 06:00:00', 100);

        $plan = app(DailyPlanner::class)->today($this->user);

        $this->assertSame('Push', $plan['focus']);
        $this->assertSame(['Bench Press', 'Dips'], array_column($plan['exercises'], 'name'));
        $this->assertNull($plan['exercises'][0]['weight_kg']); // never done: no weight to suggest
    }

    public function test_favourites_get_next_session_weights(): void
    {
        $this->travelTo('2026-11-25 06:00:00');
        $this->trained('Bench Press', '2026-11-23 06:00:00', 60);
        $this->trained('Squats', '2026-11-24 06:00:00');
        $this->trained('Pull-ups', '2026-11-24 07:00:00');

        $plan = app(DailyPlanner::class)->today($this->user);

        $this->assertSame('Push', $plan['focus']);
        $this->assertSame(60.0, $plan['exercises'][0]['weight_kg']); // unrated: same weight
    }

    public function test_rest_days_and_days_already_trained(): void
    {
        $this->travelTo('2026-11-26 08:00:00'); // Thursday
        DailySteps::factory()->for($this->user)->create(['date' => '2026-11-26', 'steps' => 3000]);
        Sanctum::actingAs($this->user);

        $this->getJson('/api/coach/plan/today')
            ->assertOk()
            ->assertJsonPath('data.type', 'rest')
            ->assertJsonPath('data.steps', ['today' => 3000, 'goal' => 8000, 'remaining' => 5000]);

        $this->travelTo('2026-11-27 12:00:00'); // Friday, after a morning session
        $this->trained('Bench Press', '2026-11-27 06:00:00');
        $this->assertSame('done', app(DailyPlanner::class)->today($this->user->refresh())['type']);
    }
}
