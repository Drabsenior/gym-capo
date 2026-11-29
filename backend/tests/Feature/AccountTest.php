<?php

namespace Tests\Feature;

use App\Models\Exercise;
use App\Models\Profile;
use App\Models\TrainerClient;
use App\Models\User;
use App\Models\WeighIn;
use App\Models\Workout;
use App\Models\WorkoutExercise;
use App\Models\WorkoutSet;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;
use ZipArchive;

class AccountTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    private User $trainer;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo('2026-11-28 10:00:00');
        Storage::fake('local');
        $this->user = User::factory()->create(['name' => 'Abel']);
        Profile::factory()->for($this->user)->create();
        $this->trainer = User::factory()->trainer()->create(['name' => 'Coach Selam']);
        $this->fill($this->user);
        Sanctum::actingAs($this->user);
    }

    /** A bit of everything: a workout, a weigh-in, food, a photo, a trainer chat. */
    private function fill(User $user): void
    {
        $workout = Workout::factory()->for($user)->create([
            'name' => 'Push day', 'started_at' => '2026-11-27 06:00:00', 'finished_at' => '2026-11-27 06:45:00',
        ]);
        $entry = WorkoutExercise::factory()->for($workout)->for(Exercise::factory()->state(['name' => 'Bench Press']))->create();
        WorkoutSet::factory()->for($entry, 'workoutExercise')->create(['weight_kg' => 70, 'reps' => 6]);
        WeighIn::factory()->for($user)->create(['date' => '2026-11-27', 'weight_kg' => 81.4]);
        $user->foodEntries()->create(['date' => '2026-11-27', 'meal' => 'lunch', 'name' => 'Shiro', 'servings' => 1, 'kcal' => 600, 'protein_g' => 25, 'carbs_g' => 70, 'fat_g' => 20]);

        Sanctum::actingAs($user);
        $this->post('/api/body-photos', [
            'photo' => UploadedFile::fake()->image('me.jpg', 800, 1000),
            'pose' => 'front',
            'taken_on' => '2026-11-27',
        ], ['Accept' => 'application/json'])->assertCreated();

        $link = TrainerClient::create(['trainer_id' => $this->trainer->id, 'client_id' => $user->id]);
        $link->messages()->create(['sender_id' => $user->id, 'body' => 'Selam coach']);
    }

    public function test_the_export_has_everything_readable(): void
    {
        $response = $this->get('/api/me/export')->assertOk();
        $this->assertSame('application/zip', $response->headers->get('Content-Type'));
        $this->assertStringContainsString('gym-capo-2026-11-28.zip', $response->headers->get('Content-Disposition'));

        $file = $response->baseResponse->getFile()->getPathname();
        $zip = new ZipArchive;
        $this->assertTrue($zip->open($file));
        $json = fn (string $name) => json_decode($zip->getFromName($name), true);

        $this->assertSame('Abel', $json('account.json')['name']);
        $this->assertSame('Bench Press', $json('workouts.json')[0]['exercises'][0]['exercise']);
        $this->assertEquals(['weight_kg' => 70, 'reps' => 6, 'warmup' => false], $json('workouts.json')[0]['exercises'][0]['sets'][0]);
        $this->assertEquals(81.4, $json('weigh_ins.json')[0]['weight_kg']);
        $this->assertSame('Shiro', $json('food_log.json')[0]['name']);
        $this->assertSame('Selam coach', $json('trainer_chats.json')[0]['messages'][0]['body']);
        $this->assertArrayNotHasKey('user_id', $json('weigh_ins.json')[0]);

        // The photo comes out as a plain JPEG, not the encrypted blob.
        $photo = $json('body_photos.json')[0]['file'];
        $bytes = $zip->getFromName("body_photos/{$photo}");
        $this->assertSame("\xFF\xD8\xFF", substr($bytes, 0, 3));
        $this->assertNotFalse($zip->getFromName('README.txt'));
        $zip->close();
    }

    public function test_deleting_needs_the_pin(): void
    {
        $this->deleteJson('/api/me', ['pin' => '111111'])->assertJsonValidationErrors('pin');

        $this->assertModelExists($this->user);
    }

    public function test_deleting_removes_everything_and_nothing_of_anyone_else(): void
    {
        $other = User::factory()->create();
        $this->fill($other);
        Sanctum::actingAs($this->user);
        $this->user->createToken('phone');
        $photoDir = "body-photos/{$this->user->id}";
        $this->assertNotEmpty(Storage::disk('local')->allFiles($photoDir));

        $this->deleteJson('/api/me', ['pin' => '258036'])->assertNoContent();

        $this->assertModelMissing($this->user);
        $this->assertEmpty(Storage::disk('local')->allFiles($photoDir));
        $this->assertSame(0, DB::table('personal_access_tokens')->where('tokenable_id', $this->user->id)->count());

        // No row anywhere still points at the deleted user...
        foreach (['user_id', 'client_id', 'sender_id'] as $column) {
            foreach (Schema::getTableListing() as $table) {
                $table = str_contains($table, '.') ? substr($table, strpos($table, '.') + 1) : $table;
                if ($table !== 'sessions' && Schema::hasColumn($table, $column)) {
                    $this->assertSame(0, DB::table($table)->where($column, $this->user->id)->count(), "{$table}.{$column}");
                }
            }
        }
        // ...while the other member's data is untouched.
        $this->assertSame(1, $other->workouts()->count());
        $this->assertSame(1, $other->bodyPhotos()->count());
        $this->assertNotEmpty(Storage::disk('local')->allFiles("body-photos/{$other->id}"));
        $this->assertSame(1, TrainerClient::where('client_id', $other->id)->count());
    }
}
