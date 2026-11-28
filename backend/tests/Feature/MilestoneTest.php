<?php

namespace Tests\Feature;

use App\Models\Exercise;
use App\Models\Milestone;
use App\Models\Profile;
use App\Models\User;
use App\Models\Workout;
use App\Models\WorkoutExercise;
use App\Models\WorkoutSet;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class MilestoneTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo('2026-11-28 12:00:00');
        $this->user = User::factory()->create();
        Profile::factory()->for($this->user)->create(['start_weight_kg' => 84, 'height_cm' => 180]);
        Sanctum::actingAs($this->user);
    }

    public function test_a_weight_milestone_fires_on_the_weigh_in_that_reaches_it(): void
    {
        $id = $this->postJson('/api/milestones', ['type' => 'body_weight', 'target' => 80])
            ->assertCreated()
            ->assertJsonPath('data.title', 'Reach 80 kg')
            ->assertJsonPath('data.baseline', 84) // JSON drops the .0
            ->assertJsonPath('data.percent', 0)
            ->assertJsonPath('milestones_achieved', [])
            ->json('data.id');

        $this->putJson('/api/weigh-ins/2026-11-27', ['weight_kg' => 82])
            ->assertJsonPath('milestones_achieved', []);
        $this->getJson('/api/milestones')
            ->assertJsonPath('data.0.current', 82)
            ->assertJsonPath('data.0.percent', 50);

        $this->putJson('/api/weigh-ins/2026-11-28', ['weight_kg' => 79.8])
            ->assertJsonCount(1, 'milestones_achieved')
            ->assertJsonPath('milestones_achieved.0.id', $id)
            ->assertJsonPath('milestones_achieved.0.percent', 100);

        // It fires once. A later weigh-in doesn't celebrate it again.
        $this->putJson('/api/weigh-ins/2026-11-28', ['weight_kg' => 79.5])
            ->assertJsonPath('milestones_achieved', []);
        $this->assertNotNull(Milestone::find($id)->achieved_at);
    }

    public function test_a_weight_gain_milestone_works_upwards(): void
    {
        $this->postJson('/api/milestones', ['type' => 'body_weight', 'target' => 88])->assertCreated();

        $this->putJson('/api/weigh-ins/2026-11-28', ['weight_kg' => 86])->assertJsonPath('milestones_achieved', []);
        $this->putJson('/api/weigh-ins/2026-11-28', ['weight_kg' => 88.2])->assertJsonCount(1, 'milestones_achieved');
    }

    public function test_a_lift_milestone_fires_when_the_workout_is_finished(): void
    {
        $bench = Exercise::factory()->create(['name' => 'Bench Press']);
        $this->postJson('/api/milestones', ['type' => 'lift', 'exercise_id' => $bench->id, 'target' => 60])
            ->assertCreated()
            ->assertJsonPath('data.title', 'Bench Press 60 kg');

        $workout = $this->postJson('/api/workouts')->json('data.id');
        $entry = $this->postJson("/api/workouts/{$workout}/exercises", ['exercise_id' => $bench->id])->json('data.id');
        $sets = "/api/workouts/{$workout}/exercises/{$entry}/sets";
        $this->postJson($sets, ['weight_kg' => 70, 'reps' => 5, 'is_warmup' => true]); // warm-ups don't count
        $this->postJson($sets, ['weight_kg' => 57.5, 'reps' => 8]);
        $this->postJson($sets, ['weight_kg' => 60, 'reps' => 6]);

        $this->postJson("/api/workouts/{$workout}/finish")
            ->assertOk()
            ->assertJsonPath('milestones_achieved.0.title', 'Bench Press 60 kg');
    }

    public function test_a_workout_count_milestone(): void
    {
        Workout::factory()->for($this->user)->finished()->count(2)->create();
        $this->postJson('/api/milestones', ['type' => 'workouts', 'target' => 3])
            ->assertJsonPath('data.percent', 66);

        $workout = Workout::factory()->for($this->user)->create();
        WorkoutSet::factory()->for(WorkoutExercise::factory()->for($workout), 'workoutExercise')->create();

        $this->postJson("/api/workouts/{$workout->id}/finish")
            ->assertJsonPath('milestones_achieved.0.title', '3 workouts done');
    }

    public function test_a_step_milestone_fires_from_a_health_sync(): void
    {
        $this->postJson('/api/milestones', ['type' => 'step_day', 'target' => 10000])
            ->assertJsonPath('data.title', '10,000 steps in a day');

        $this->postJson('/api/steps/sync', ['entries' => [['date' => '2026-11-28', 'value' => 10250]]])
            ->assertJsonPath('milestones_achieved.0.title', '10,000 steps in a day');
    }

    public function test_a_milestone_already_met_fires_as_soon_as_it_is_made(): void
    {
        Workout::factory()->for($this->user)->finished()->count(5)->create();

        $this->postJson('/api/milestones', ['type' => 'workouts', 'target' => 5])
            ->assertCreated()
            ->assertJsonPath('data.percent', 100)
            ->assertJsonPath('milestones_achieved.0.title', '5 workouts done');
    }

    public function test_targets_are_checked(): void
    {
        // 180 cm × BMI 18.5 = 60 kg floor (Principle 4).
        $this->postJson('/api/milestones', ['type' => 'body_weight', 'target' => 55])
            ->assertJsonValidationErrors(['target' => 'healthy weight']);
        $this->postJson('/api/milestones', ['type' => 'body_weight', 'target' => 84.2])
            ->assertJsonValidationErrors(['target' => 'already there']);
        $this->postJson('/api/milestones', ['type' => 'lift', 'target' => 60])
            ->assertJsonValidationErrors('exercise_id');
        $this->postJson('/api/milestones', ['type' => 'workouts', 'target' => 5, 'exercise_id' => 1])
            ->assertJsonValidationErrors('exercise_id');
        $this->postJson('/api/milestones', ['type' => 'step_day', 'target' => 50])
            ->assertJsonValidationErrors('target');
        $this->postJson('/api/milestones', ['type' => 'flying', 'target' => 50])
            ->assertJsonValidationErrors('type');
    }

    public function test_open_milestones_come_first_and_other_users_are_invisible(): void
    {
        Milestone::factory()->for($this->user)->create(['target' => 50, 'achieved_at' => now()->subDay()]);
        $open = Milestone::factory()->for($this->user)->create(['target' => 20]);
        $theirs = Milestone::factory()->create();

        $this->getJson('/api/milestones')
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.id', $open->id)
            ->assertJsonPath('data.1.percent', 100);

        $this->deleteJson("/api/milestones/{$theirs->id}")->assertNotFound();
        $this->deleteJson("/api/milestones/{$open->id}")->assertNoContent();
    }
}
