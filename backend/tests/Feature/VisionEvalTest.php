<?php

namespace Tests\Feature;

use App\Vision\Providers\FakeVisionModel;
use App\Vision\VisionException;
use App\Vision\VisionModel;
use App\Vision\VisionRequest;
use Database\Seeders\FoodSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\File;
use Tests\TestCase;

class VisionEvalTest extends TestCase
{
    use RefreshDatabase;

    private string $dir;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(FoodSeeder::class);

        // A tiny suite: photo width stands in for "what's in the picture".
        $this->dir = storage_path('framework/testing/vision-evals');
        File::deleteDirectory($this->dir);
        File::ensureDirectoryExists("{$this->dir}/photos");
        foreach (['press' => 301, 'cat' => 302, 'plate' => 303, 'rack' => 304] as $name => $width) {
            File::put("{$this->dir}/photos/{$name}.jpg", UploadedFile::fake()->image("{$name}.jpg", $width, 200)->getContent());
        }
        File::put("{$this->dir}/cases.json", json_encode(['cases' => [
            ['id' => 'press', 'kind' => 'equipment', 'image' => 'press.jpg', 'expect' => 'leg_press'],
            ['id' => 'cat', 'kind' => 'equipment', 'image' => 'cat.jpg', 'expect' => 'unknown'],
            ['id' => 'rack', 'kind' => 'equipment', 'image' => 'rack.jpg', 'expect' => 'power_rack'],
            ['id' => 'plate', 'kind' => 'meal', 'image' => 'plate.jpg', 'must' => ['Injera'], 'any' => ['Tibs', 'Kitfo']],
            ['id' => 'cat-food', 'kind' => 'meal', 'image' => 'cat.jpg', 'expect_food' => false],
        ]]));
        config(['vision.evals_path' => $this->dir]);

        $width = fn (VisionRequest $r) => getimagesizefromstring($r->jpeg)[0];
        $this->app->instance(VisionModel::class, new FakeVisionModel([
            'equipment' => fn (VisionRequest $r) => match ($width($r)) {
                301 => ['equipment' => 'leg_press', 'confidence' => 'high', 'seen' => 'A sled.', 'alternatives' => []],
                302 => ['equipment' => 'unknown', 'confidence' => 'high', 'seen' => 'A cat.', 'alternatives' => []],
                // Wrong, but the right answer is among the "maybe" options.
                304 => ['equipment' => 'smith_machine', 'confidence' => 'medium', 'seen' => 'A rack.', 'alternatives' => ['power_rack']],
            },
            'meal' => fn (VisionRequest $r) => match ($width($r)) {
                303 => ['is_food' => true, 'confidence' => 'high', 'items' => [['food' => 'Injera', 'name' => 'Injera', 'servings' => 1, 'kcal' => 0, 'protein_g' => 0]]],
                302 => throw VisionException::blocked(),
            },
        ]));
    }

    public function test_it_grades_each_photo_and_writes_a_report(): void
    {
        $this->artisan('vision:eval', ['--out' => "{$this->dir}/reports"])
            ->expectsOutputToContain('2/5 photos passed with the fake model.')
            ->assertSuccessful();

        $md = File::get("{$this->dir}/reports/latest-fake.md");
        $this->assertStringContainsString('| Equipment | 2/3 (near misses: 1) |', $md);
        $this->assertStringContainsString('| rack | 🟡 | smith_machine (medium) | identified: expected power_rack, got smith_machine (medium) |', $md);
        $this->assertStringContainsString('| plate | ❌ | Injera ×1 (180 kcal, catalog) | any: none of Tibs, Kitfo |', $md);
        $this->assertStringContainsString('| cat-food | ❌ | — | answered: blocked:', $md);
        $this->assertStringContainsString('- **press**: A sled.', $md);
    }

    public function test_one_case_can_run_alone(): void
    {
        $this->artisan('vision:eval', ['--only' => 'press', '--out' => "{$this->dir}/reports"])
            ->expectsOutputToContain('1/1 photos passed')
            ->assertSuccessful();

        // A quick check doesn't overwrite the full report.
        $this->assertFileDoesNotExist("{$this->dir}/reports/latest-fake.md");
    }
}
