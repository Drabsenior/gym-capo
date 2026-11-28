<?php

namespace Tests\Feature;

use App\Models\Exercise;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ExerciseLibraryTest extends TestCase
{
    use RefreshDatabase;

    public function test_it_needs_a_login(): void
    {
        $this->getJson('/api/exercises')->assertUnauthorized();
    }

    public function test_it_searches_and_filters(): void
    {
        Sanctum::actingAs(User::factory()->create());
        Exercise::factory()->create(['name' => 'Bench Press', 'category' => 'Chest']);
        Exercise::factory()->create(['name' => 'Incline Bench Press', 'category' => 'Chest']);
        Exercise::factory()->create(['name' => 'Squat', 'category' => 'Legs']);

        $this->getJson('/api/exercises?search=bench')
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.name', 'Bench Press')
            ->assertJsonMissingPath('data.0.description');

        $this->getJson('/api/exercises?category=Legs')
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Squat');

        $this->getJson('/api/exercises/categories')
            ->assertExactJson(['data' => ['Chest', 'Legs']]);
    }

    public function test_best_matches_and_photos_come_first(): void
    {
        Sanctum::actingAs(User::factory()->create());
        Exercise::factory()->create(['name' => '1 Leg Box Squat']);
        Exercise::factory()->create(['name' => 'Squat', 'image_url' => 'https://wger.de/squat.png']);
        Exercise::factory()->create(['name' => 'Squat Jump']);

        $this->getJson('/api/exercises')
            ->assertJsonPath('data.0.name', 'Squat'); // has a photo

        $this->getJson('/api/exercises?search=squat')
            ->assertJsonPath('data.0.name', 'Squat')
            ->assertJsonPath('data.1.name', 'Squat Jump')
            ->assertJsonPath('data.2.name', '1 Leg Box Squat'); // contains, not starts with
    }

    public function test_one_exercise_includes_description_and_credit(): void
    {
        Sanctum::actingAs(User::factory()->create());
        $exercise = Exercise::factory()->create([
            'wger_uuid' => fake()->uuid(),
            'license_author' => 'deusinvictus',
        ]);

        $this->getJson("/api/exercises/{$exercise->id}")
            ->assertOk()
            ->assertJsonPath('data.attribution.source', 'wger.de')
            ->assertJsonPath('data.attribution.author', 'deusinvictus')
            ->assertJsonStructure(['data' => ['description']]);
    }
}
