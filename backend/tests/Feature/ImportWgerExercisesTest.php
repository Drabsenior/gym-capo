<?php

namespace Tests\Feature;

use App\Models\Exercise;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class ImportWgerExercisesTest extends TestCase
{
    use RefreshDatabase;

    private function fakeWger(): void
    {
        // Http::fake intercepts the HTTP client, so the test never touches
        // the network and always sees the same two pages.
        Http::fake([
            'wger.de/*offset=0' => Http::response($this->fixture('wger-page-1.json')),
            'wger.de/*offset=50' => Http::response($this->fixture('wger-page-2.json')),
        ]);
    }

    private function fixture(string $name): array
    {
        return json_decode(file_get_contents(base_path("tests/Fixtures/{$name}")), true);
    }

    public function test_it_imports_english_exercises_across_pages(): void
    {
        $this->fakeWger();

        $this->artisan('exercises:import-wger')
            ->expectsOutputToContain('Imported 2 exercises, skipped 1')
            ->assertSuccessful();

        $bench = Exercise::firstWhere('name', 'Bench Press');
        $this->assertSame('Chest', $bench->category);
        $this->assertSame(['Chest'], $bench->primary_muscles);
        $this->assertSame(['Triceps brachii'], $bench->secondary_muscles, 'falls back to the Latin name');
        $this->assertSame(['Barbell', 'Bench'], $bench->equipment);
        $this->assertSame("Lie on the bench.\n• Lower the bar\n• Press it up & lock out", $bench->description);
        $this->assertSame('https://wger.de/media/bench.png', $bench->image_url);
        $this->assertSame('deusinvictus', $bench->license_author);
        $this->assertNotNull(Exercise::firstWhere('name', 'Squat'));
    }

    public function test_running_it_again_updates_instead_of_duplicating(): void
    {
        $this->fakeWger();

        $this->artisan('exercises:import-wger')->assertSuccessful();
        $this->artisan('exercises:import-wger')->assertSuccessful();

        $this->assertSame(2, Exercise::count());
    }
}
