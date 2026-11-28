<?php

namespace Tests\Feature;

use App\Models\Food;
use App\Models\Profile;
use App\Models\User;
use Database\Seeders\FoodSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class FoodLogTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo('2026-11-28 12:00:00');
        $this->seed(FoodSeeder::class);
        $this->user = User::factory()->create();
        Profile::factory()->for($this->user)->create([
            'sex' => 'male', 'height_cm' => 180, 'birth_date' => '1996-01-01',
            'start_weight_kg' => 80, 'goal' => 'lose_fat', 'training_days' => [1, 3, 5],
        ]);
        Sanctum::actingAs($this->user);
    }

    private function food(string $name): Food
    {
        return Food::where('name', $name)->firstOrFail();
    }

    public function test_logging_catalog_foods_adds_up_the_day(): void
    {
        $this->postJson('/api/food-log', ['date' => '2026-11-28', 'meal' => 'lunch', 'food_id' => $this->food('Injera')->id, 'servings' => 2])
            ->assertCreated()
            ->assertJsonPath('data.entries.0.name', 'Injera')
            ->assertJsonPath('data.entries.0.kcal', 360);

        $this->postJson('/api/food-log', ['date' => '2026-11-28', 'meal' => 'lunch', 'food_id' => $this->food('Tibs')->id])
            ->assertCreated()
            ->assertJsonPath('data.totals.kcal', 810)        // 360 + 450
            ->assertJsonPath('data.totals.protein_g', 52)    // 12 + 40
            ->assertJsonPath('data.targets.kcal', 2080)
            ->assertJsonPath('data.remaining.kcal', 1270)
            ->assertJsonPath('data.remaining.protein_g', 92); // 144 − 52
    }

    public function test_custom_foods_and_corrected_estimates(): void
    {
        // Something not in the list.
        $this->postJson('/api/food-log', ['date' => '2026-11-28', 'meal' => 'snack', 'name' => "Mum's cake", 'kcal' => 320])
            ->assertCreated()
            ->assertJsonPath('data.entries.0.name', "Mum's cake")
            ->assertJsonPath('data.entries.0.protein_g', 0);

        // A bigger plate of tibs than our estimate: the user's number wins.
        $this->postJson('/api/food-log', ['date' => '2026-11-28', 'meal' => 'dinner', 'food_id' => $this->food('Tibs')->id, 'kcal' => 600])
            ->assertJsonPath('data.entries.1.kcal', 600)
            ->assertJsonPath('data.entries.1.protein_g', 40);

        $this->postJson('/api/food-log', ['date' => '2026-11-28', 'meal' => 'snack'])
            ->assertJsonValidationErrors(['name' => 'Pick a food', 'kcal' => 'rough guess']);
    }

    public function test_changing_servings_rescales_the_numbers(): void
    {
        $id = $this->postJson('/api/food-log', ['date' => '2026-11-28', 'meal' => 'breakfast', 'food_id' => $this->food('Egg')->id, 'servings' => 2])
            ->json('data.entries.0.id');

        $this->patchJson("/api/food-log/{$id}", ['servings' => 3])
            ->assertOk()
            ->assertJsonPath('data.entries.0.kcal', 216)        // 72 × 3
            ->assertJsonPath('data.entries.0.protein_g', 18.9); // 6.3 × 3

        $this->patchJson("/api/food-log/{$id}", ['meal' => 'snack', 'kcal' => 200])
            ->assertJsonPath('data.entries.0.meal', 'snack')
            ->assertJsonPath('data.entries.0.kcal', 200);

        $this->deleteJson("/api/food-log/{$id}")->assertOk()->assertJsonPath('data.entries', []);
    }

    public function test_entries_are_private_and_dates_are_checked(): void
    {
        $theirs = User::factory()->create()->foodEntries()->create(['date' => '2026-11-28', 'meal' => 'lunch', 'name' => 'x', 'kcal' => 1]);
        $this->patchJson("/api/food-log/{$theirs->id}", ['kcal' => 2])->assertNotFound();
        $this->deleteJson("/api/food-log/{$theirs->id}")->assertNotFound();

        $this->postJson('/api/food-log', ['date' => '2026-11-29', 'meal' => 'lunch', 'name' => 'x', 'kcal' => 1])
            ->assertJsonValidationErrors('date');
        $this->getJson('/api/food-log')->assertJsonPath('data.date', '2026-11-28')->assertJsonPath('data.entries', []);
    }

    public function test_the_catalog_searches_and_remembers_recent_foods(): void
    {
        $this->postJson('/api/food-log', ['date' => '2026-11-28', 'meal' => 'lunch', 'food_id' => $this->food('Shiro wat')->id]);

        $this->getJson('/api/foods?search=wat')
            ->assertOk()
            ->assertJsonCount(3, 'data') // Doro, Misir, Shiro
            ->assertJsonPath('recent', [$this->food('Shiro wat')->id]);

        $this->getJson('/api/foods?category=ethiopian')->assertJsonCount(15, 'data');
    }
}
