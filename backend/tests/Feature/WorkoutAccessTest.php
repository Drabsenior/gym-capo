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

class WorkoutAccessTest extends TestCase
{
    use RefreshDatabase;

    public function test_someone_elses_workout_looks_like_it_does_not_exist(): void
    {
        $theirs = WorkoutExercise::factory()->create();
        $set = WorkoutSet::factory()->for($theirs)->create();
        Sanctum::actingAs(User::factory()->create());

        $w = $theirs->workout_id;
        $this->getJson("/api/workouts/{$w}")->assertNotFound();
        $this->postJson("/api/workouts/{$w}/finish")->assertNotFound();
        $this->deleteJson("/api/workouts/{$w}")->assertNotFound();
        $this->postJson("/api/workouts/{$w}/exercises", ['exercise_id' => Exercise::factory()->create()->id])->assertNotFound();
        $this->postJson("/api/workouts/{$w}/exercises/{$theirs->id}/sets", ['weight_kg' => 1, 'reps' => 1])->assertNotFound();
        $this->deleteJson("/api/workouts/{$w}/exercises/{$theirs->id}/sets/{$set->id}")->assertNotFound();
    }

    public function test_a_child_must_belong_to_the_parent_in_the_url(): void
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);
        $mine = Workout::factory()->for($user)->create();
        $otherEntry = WorkoutExercise::factory()->for(Workout::factory()->for($user))->create();

        // Both belong to me, but entry is not part of $mine.
        $this->patchJson("/api/workouts/{$mine->id}/exercises/{$otherEntry->id}", ['difficulty' => 'easy'])
            ->assertNotFound();
    }

    public function test_history_only_shows_my_finished_workouts(): void
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);
        Workout::factory()->for($user)->finished()->create();
        Workout::factory()->for($user)->create(); // still running
        Workout::factory()->finished()->create(); // someone else's

        $this->getJson('/api/workouts')->assertJsonCount(1, 'data');
    }
}
