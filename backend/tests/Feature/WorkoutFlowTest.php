<?php

namespace Tests\Feature;

use App\Models\Exercise;
use App\Models\User;
use App\Models\Workout;
use App\Models\WorkoutExercise;
use App\Models\WorkoutSet;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class WorkoutFlowTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->user = User::factory()->create();
        Sanctum::actingAs($this->user);
    }

    public function test_a_full_session_from_start_to_finish(): void
    {
        $this->freezeTime();
        $bench = Exercise::factory()->create(['name' => 'Bench Press']);

        $workoutId = $this->postJson('/api/workouts', ['name' => 'Push day'])
            ->assertCreated()
            ->json('data.id');

        $entryId = $this->postJson("/api/workouts/{$workoutId}/exercises", [
            'exercise_id' => $bench->id,
            'equipment_note' => 'Bench #2',
            'variation' => 'Wide grip',
        ])->assertCreated()
            ->assertJsonPath('data.position', 1)
            ->assertJsonPath('data.exercise.name', 'Bench Press')
            ->json('data.id');

        $sets = "/api/workouts/{$workoutId}/exercises/{$entryId}/sets";
        $this->postJson($sets, ['weight_kg' => 20, 'reps' => 12, 'is_warmup' => true])->assertCreated();
        $this->postJson($sets, ['weight_kg' => 60, 'reps' => 8, 'rest_seconds' => 120])->assertCreated();
        $this->postJson($sets, ['weight_kg' => 60, 'reps' => 7])
            ->assertCreated()
            ->assertJsonPath('data.position', 3);

        $this->travel(4)->minutes();
        $this->patchJson("/api/workouts/{$workoutId}/exercises/{$entryId}", ['difficulty' => 'hard'])
            ->assertOk()
            ->assertJsonPath('data.difficulty', 'hard')
            ->assertJsonPath('data.duration_seconds', 240);

        $this->travel(20)->minutes();
        $this->postJson("/api/workouts/{$workoutId}/finish")
            ->assertOk()
            ->assertJsonPath('data.summary.duration_seconds', 24 * 60)
            ->assertJsonPath('data.summary.sets', 2) // warm-up excluded
            ->assertJsonPath('data.summary.reps', 15)
            ->assertJsonPath('data.summary.volume_kg', 900); // 60×8 + 60×7

        $this->getJson('/api/workouts/active')->assertNoContent();
        $this->getJson('/api/workouts')
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.exercises.0.variation', 'Wide grip');
    }

    public function test_starting_twice_returns_the_running_workout(): void
    {
        $first = $this->postJson('/api/workouts')->assertCreated()->json('data.id');

        $this->postJson('/api/workouts')->assertOk()->assertJsonPath('data.id', $first);
        $this->getJson('/api/workouts/active')->assertJsonPath('data.id', $first);
    }

    public function test_an_empty_workout_cannot_be_finished_but_can_be_discarded(): void
    {
        $id = $this->postJson('/api/workouts')->json('data.id');

        $this->postJson("/api/workouts/{$id}/finish")
            ->assertUnprocessable()
            ->assertJsonValidationErrors('workout');

        $this->deleteJson("/api/workouts/{$id}")->assertNoContent();
        $this->assertDatabaseMissing('workouts', ['id' => $id]);
    }

    public function test_sets_are_validated_and_can_be_fixed(): void
    {
        $entry = WorkoutExercise::factory()
            ->for(Workout::factory()->for($this->user))
            ->create();
        $url = "/api/workouts/{$entry->workout_id}/exercises/{$entry->id}/sets";

        $this->postJson($url, ['weight_kg' => -5, 'reps' => 0])
            ->assertJsonValidationErrors(['weight_kg', 'reps']);

        $setId = $this->postJson($url, ['weight_kg' => 50, 'reps' => 8])->json('data.id');
        $this->patchJson("{$url}/{$setId}", ['reps' => 10])->assertJsonPath('data.reps', 10);
        $this->deleteJson("{$url}/{$setId}")->assertNoContent();
    }

    public function test_the_suggestion_uses_the_last_session_and_how_it_felt(): void
    {
        $bench = Exercise::factory()->create();
        $last = WorkoutExercise::factory()
            ->for(Workout::factory()->finished()->for($this->user))
            ->for($bench)
            ->create(['difficulty' => 'moderate']);
        WorkoutSet::factory()->for($last)->create(['weight_kg' => 20, 'reps' => 10, 'is_warmup' => true]);
        WorkoutSet::factory()->for($last)->create(['weight_kg' => 60, 'reps' => 8, 'position' => 2]);
        WorkoutSet::factory()->for($last)->create(['weight_kg' => 60, 'reps' => 6, 'position' => 3]);

        $this->getJson("/api/exercises/{$bench->id}/suggestion")
            ->assertOk()
            ->assertJsonPath('data.last.difficulty', 'moderate')
            ->assertJsonCount(2, 'data.last.sets')
            ->assertJsonPath('data.suggestion.weight_kg', 62.5)
            ->assertJsonPath('data.suggestion.reps', 8);
    }

    public function test_no_history_means_no_suggestion(): void
    {
        $exercise = Exercise::factory()->create();

        $this->getJson("/api/exercises/{$exercise->id}/suggestion")
            ->assertOk()
            ->assertJsonPath('data', null);
    }
}
