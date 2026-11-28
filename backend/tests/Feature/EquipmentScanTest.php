<?php

namespace Tests\Feature;

use App\Models\Exercise;
use App\Models\User;
use App\Vision\Providers\FakeVisionModel;
use App\Vision\VisionException;
use App\Vision\VisionModel;
use App\Vision\VisionRequest;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class EquipmentScanTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Sanctum::actingAs(User::factory()->create());
    }

    /** @param  array<string, mixed>|\Closure  $answer */
    private function answers(array|\Closure $answer): void
    {
        $this->app->instance(VisionModel::class, new FakeVisionModel(['equipment' => $answer]));
    }

    private function scan(?UploadedFile $photo = null): TestResponse
    {
        return $this->post('/api/scan/equipment', [
            'photo' => $photo ?? UploadedFile::fake()->image('machine.jpg', 3000, 2000),
        ], ['Accept' => 'application/json']);
    }

    public function test_a_recognised_machine_comes_back_with_our_how_to_and_library_exercises(): void
    {
        Exercise::factory()->create(['name' => 'Close-grip Lat Pull Down', 'category' => 'Back']);
        Exercise::factory()->create(['name' => 'Lat Pull Down (Leaning Back)', 'category' => 'Back']);

        $data = $this->scan()->assertOk()->json('data');

        $this->assertTrue($data['recognized']);
        $this->assertSame('lat_pulldown', $data['equipment']['key']);
        $this->assertSame('Lat pulldown', $data['equipment']['name']);
        $this->assertNotEmpty($data['equipment']['steps']);
        $this->assertNotEmpty($data['equipment']['tips']);
        // Only exercises the library has, in the catalog's order.
        $this->assertSame(['Lat Pull Down (Leaning Back)', 'Close-grip Lat Pull Down'], array_column($data['equipment']['exercises'], 'name'));
        $this->assertSame(['seated_cable_row'], array_column($data['maybe'], 'key'));
        $this->assertSame('fake', $data['model']);
    }

    public function test_the_photo_is_cleaned_and_shrunk_before_the_model_sees_it(): void
    {
        $seen = null;
        $this->answers(function (VisionRequest $r) use (&$seen) {
            $seen = $r;

            return FakeVisionModel::DEFAULTS['equipment'];
        });

        $this->scan(UploadedFile::fake()->image('big.png', 3000, 2000))->assertOk();

        $this->assertStringStartsWith("\xFF\xD8", $seen->jpeg); // re-encoded as JPEG
        $this->assertSame([1024, 683], array_slice(getimagesizefromstring($seen->jpeg), 0, 2));
        $this->assertContains('leg_press', $seen->schema['properties']['equipment']['enum']);
        $this->assertContains('unknown', $seen->schema['properties']['equipment']['enum']);
    }

    public function test_a_low_confidence_guess_becomes_a_question_not_an_answer(): void
    {
        $this->answers(['equipment' => 'leg_press', 'confidence' => 'low', 'seen' => 'A sled.', 'alternatives' => ['hack_squat', 'leg_press']]);

        $data = $this->scan()->assertOk()->json('data');

        $this->assertFalse($data['recognized']);
        $this->assertNull($data['equipment']);
        $this->assertSame(['leg_press', 'hack_squat'], array_column($data['maybe'], 'key'));
    }

    public function test_made_up_or_unknown_answers_are_not_trusted(): void
    {
        $this->answers(['equipment' => 'flux_capacitor', 'confidence' => 'very high', 'seen' => str_repeat('x', 500), 'alternatives' => ['nope', 42]]);

        $data = $this->scan()->assertOk()->json('data');

        $this->assertFalse($data['recognized']);
        $this->assertSame('low', $data['confidence']);
        $this->assertSame([], $data['maybe']);
        $this->assertSame(160, mb_strlen($data['seen']));

        $this->answers(['equipment' => 'unknown', 'confidence' => 'high', 'seen' => 'A cat.', 'alternatives' => []]);
        $this->assertFalse($this->scan()->assertOk()->json('data.recognized'));
    }

    public function test_model_trouble_becomes_a_clear_status_for_the_app(): void
    {
        $this->answers(fn () => throw VisionException::busy(30));
        $this->scan()->assertStatus(429)->assertHeader('Retry-After', '30')->assertJsonPath('reason', 'busy');

        $this->answers(fn () => throw VisionException::blocked());
        $this->scan()->assertStatus(422)->assertJsonPath('reason', 'blocked');

        $this->answers(fn () => throw VisionException::failed('bad key'));
        $this->scan()->assertStatus(502)->assertJsonPath('reason', 'failed')
            ->assertJsonMissing(['message' => 'bad key']); // details stay in the log
    }

    public function test_it_needs_a_real_image(): void
    {
        $this->post('/api/scan/equipment', [], ['Accept' => 'application/json'])->assertJsonValidationErrors('photo');
        $this->scan(UploadedFile::fake()->createWithContent('fake.jpg', 'not an image'))->assertJsonValidationErrors('photo');
    }

    public function test_scans_are_capped_per_user_per_day(): void
    {
        config(['vision.per_day' => 2, 'vision.per_minute' => 100]);

        $this->scan()->assertOk();
        $this->scan()->assertOk();
        $this->scan()->assertStatus(429)->assertJsonPath('reason', 'daily_limit');
    }

    public function test_the_catalog_can_be_browsed_by_hand(): void
    {
        $list = $this->getJson('/api/equipment')->assertOk()->json('data');
        $this->assertGreaterThanOrEqual(30, count($list));

        $this->getJson('/api/equipment/treadmill')->assertOk()->assertJsonPath('data.name', 'Treadmill');
        $this->getJson('/api/equipment/time_machine')->assertNotFound();
    }

    public function test_every_catalog_entry_is_complete(): void
    {
        foreach (require database_path('data/equipment.php') as $key => $item) {
            $this->assertMatchesRegularExpression('/^[a-z_]+$/', $key);
            $this->assertContains($item['kind'], ['machine', 'cable', 'free_weight', 'rack', 'bodyweight', 'cardio'], $key);
            $this->assertGreaterThanOrEqual(3, count($item['steps']), $key);
            $this->assertGreaterThanOrEqual(2, count($item['tips']), $key);
            $this->assertNotEmpty($item['muscles'], $key);
            $this->assertNotEmpty($item['exercises'], $key);
        }
    }

    public function test_guests_cannot_scan(): void
    {
        $this->app['auth']->forgetGuards();
        $this->postJson('/api/scan/equipment')->assertUnauthorized();
    }
}
