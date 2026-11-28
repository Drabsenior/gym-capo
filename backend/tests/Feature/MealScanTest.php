<?php

namespace Tests\Feature;

use App\Models\Food;
use App\Models\User;
use App\Vision\Providers\FakeVisionModel;
use App\Vision\VisionModel;
use App\Vision\VisionRequest;
use Database\Seeders\FoodSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class MealScanTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo('2026-11-28 12:00:00');
        $this->seed(FoodSeeder::class);
        $this->user = User::factory()->create();
        Sanctum::actingAs($this->user);
    }

    /** @param  array<string, mixed>|\Closure  $answer */
    private function answers(array|\Closure $answer): void
    {
        $this->app->instance(VisionModel::class, new FakeVisionModel(['meal' => $answer]));
    }

    private function scan(): TestResponse
    {
        return $this->post('/api/scan/meal', ['photo' => UploadedFile::fake()->image('plate.jpg', 1200, 900)], ['Accept' => 'application/json']);
    }

    public function test_catalog_foods_get_catalog_nutrition_not_the_models_numbers(): void
    {
        $this->answers(['is_food' => true, 'confidence' => 'high', 'items' => [
            ['food' => 'Injera', 'name' => 'injera', 'servings' => 1.5, 'kcal' => 9999, 'protein_g' => 999],
            ['food' => 'Tibs', 'name' => 'beef tibs', 'servings' => 1, 'kcal' => 1, 'protein_g' => 1],
        ]]);

        $data = $this->scan()->assertOk()->json('data');
        $injera = Food::where('name', 'Injera')->first();

        $this->assertTrue($data['is_food']);
        $this->assertSame(['Injera', 'Tibs'], array_column($data['items'], 'name'));
        $this->assertSame($injera->id, $data['items'][0]['food_id']);
        $this->assertSame(1.5, $data['items'][0]['servings']);
        $this->assertSame(270, $data['items'][0]['kcal']); // 180 × 1.5
        $this->assertSame(180, $data['items'][0]['per_serving']['kcal']);
        $this->assertSame('catalog', $data['items'][0]['source']);
        $this->assertSame(270 + 450, $data['totals']['kcal']);
    }

    public function test_unknown_foods_keep_a_bounded_ai_estimate(): void
    {
        $this->answers(['is_food' => true, 'confidence' => 'medium', 'items' => [
            ['food' => 'Other', 'name' => 'Avocado juice', 'servings' => 3, 'kcal' => 320, 'protein_g' => 4],
            ['food' => 'Other', 'name' => 'Mystery feast', 'servings' => 1, 'kcal' => 50000, 'protein_g' => -5],
            ['food' => 'Other', 'name' => '', 'servings' => 1, 'kcal' => 100, 'protein_g' => 1],
            ['food' => 'Other', 'name' => 'No calories given', 'servings' => 1],
            'garbage',
        ]]);

        $items = $this->scan()->assertOk()->json('data.items');

        $this->assertSame(['Avocado juice', 'Mystery feast'], array_column($items, 'name'));
        $this->assertSame([null, 1, 320, 'ai_estimate'], [$items[0]['food_id'], $items[0]['servings'], $items[0]['kcal'], $items[0]['source']]);
        $this->assertSame([2000, 0], [$items[1]['kcal'], $items[1]['protein_g']]);
    }

    public function test_the_same_food_twice_becomes_one_line_and_portions_stay_in_range(): void
    {
        $this->answers(['is_food' => true, 'confidence' => 'high', 'items' => [
            ['food' => 'injera', 'name' => 'Injera', 'servings' => 1, 'kcal' => 0, 'protein_g' => 0],
            ['food' => 'Injera', 'name' => 'Injera', 'servings' => 0.6, 'kcal' => 0, 'protein_g' => 0],
            ['food' => 'Shiro wat', 'name' => 'Shiro', 'servings' => 40, 'kcal' => 0, 'protein_g' => 0],
            ['food' => 'Egg', 'name' => 'Egg', 'servings' => 0, 'kcal' => 0, 'protein_g' => 0],
        ]]);

        $items = collect($this->scan()->assertOk()->json('data.items'))->keyBy('name');

        $this->assertSame(1.5, $items['Injera']['servings']); // 1 + 0.5 (0.6 rounds to a quarter)
        $this->assertEquals(5, $items['Shiro wat']['servings']); // capped (JSON drops the .0)
        $this->assertSame(0.25, $items['Egg']['servings']); // at least a quarter
    }

    public function test_a_photo_without_food_says_so(): void
    {
        $this->answers(['is_food' => false, 'confidence' => 'high', 'items' => [['food' => 'Injera', 'name' => 'Injera', 'servings' => 1, 'kcal' => 0, 'protein_g' => 0]]]);
        $data = $this->scan()->assertOk()->json('data');
        $this->assertSame([false, [], 0], [$data['is_food'], $data['items'], $data['totals']['kcal']]);

        $this->answers(['is_food' => true, 'confidence' => 'low', 'items' => []]);
        $this->assertFalse($this->scan()->assertOk()->json('data.is_food'));
    }

    public function test_the_model_gets_the_catalog_with_serving_sizes(): void
    {
        $seen = null;
        $this->answers(function (VisionRequest $r) use (&$seen) {
            $seen = $r;

            return FakeVisionModel::DEFAULTS['meal'];
        });

        $this->scan()->assertOk();

        $this->assertSame('meal', $seen->task);
        $this->assertStringContainsString('- Injera (1 serving = 1 piece (150 g))', $seen->prompt);
        $enum = $seen->schema['properties']['items']['items']['properties']['food']['enum'];
        $this->assertContains('Kitfo', $enum);
        $this->assertContains('Other', $enum);
    }

    public function test_scanning_logs_nothing_until_the_user_confirms(): void
    {
        $this->scan()->assertOk();
        $this->assertSame(0, $this->user->foodEntries()->count());
    }

    public function test_a_confirmed_scan_logs_every_item_at_once(): void
    {
        $injera = Food::where('name', 'Injera')->first();

        $day = $this->postJson('/api/food-log/batch', [
            'date' => '2026-11-28',
            'meal' => 'lunch',
            'items' => [
                ['food_id' => $injera->id, 'servings' => 2],
                ['name' => 'Avocado juice', 'kcal' => 320, 'protein_g' => 4],
            ],
        ])->assertCreated()->json('data');

        $this->assertSame(360 + 320, $day['totals']['kcal']);
        $this->assertSame(['Injera', 'Avocado juice'], $this->user->foodEntries()->orderBy('id')->pluck('name')->all());
    }

    public function test_a_bad_item_logs_nothing(): void
    {
        $injera = Food::where('name', 'Injera')->first();

        $this->postJson('/api/food-log/batch', [
            'date' => '2026-11-28',
            'meal' => 'lunch',
            'items' => [['food_id' => $injera->id], ['name' => 'Mystery']],
        ])->assertJsonValidationErrors('items.1.kcal');
        $this->postJson('/api/food-log/batch', ['date' => '2026-11-28', 'meal' => 'lunch', 'items' => []])
            ->assertJsonValidationErrors('items');

        $this->assertSame(0, $this->user->foodEntries()->count());
    }
}
