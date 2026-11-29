<?php

namespace Tests\Feature;

use App\Import\ExerciseMatcher;
use App\Models\Exercise;
use App\Models\User;
use App\Models\Workout;
use App\Models\WorkoutExercise;
use App\Vision\Providers\FakeVideoUploader;
use App\Vision\Providers\FakeVisionModel;
use App\Vision\VideoUploader;
use App\Vision\VisionModel;
use App\Vision\VisionRequest;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Http;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class WorkoutImportTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    private ?VisionRequest $seen = null;

    protected function setUp(): void
    {
        parent::setUp();
        $this->user = User::factory()->create();
        Sanctum::actingAs($this->user);
        foreach (['Dumbbell Goblet Squat' => 'Legs', 'Barbell Lunges Walking' => 'Legs', 'Double Leg Calf Raise' => 'Calves',
            'Calf Press Using Leg Press Machine' => 'Calves', 'Squats' => 'Legs', 'Squats (Custom)' => 'Legs', 'Barbell Romanian Deadlift (RDL)' => 'Legs'] as $name => $cat) {
            Exercise::factory()->create(['name' => $name, 'category' => $cat]);
        }
        $this->app->instance(VisionModel::class, new FakeVisionModel(['workout' => function (VisionRequest $r) {
            $this->seen = $r;

            return FakeVisionModel::DEFAULTS['workout'];
        }]));
        Http::preventStrayRequests();
    }

    public function test_a_tiktok_link_becomes_a_draft_from_its_caption_and_thumbnail(): void
    {
        Http::fake([
            'www.tiktok.com/oembed*' => Http::response(['title' => 'Leg day 🔥 goblet squats 3x12, lunges, calf raises 3x15', 'author_name' => 'coach.selam', 'thumbnail_url' => 'https://p16.tiktokcdn.com/thumb.jpg']),
            'p16.tiktokcdn.com/*' => Http::response(UploadedFile::fake()->image('t.jpg', 720, 1280)->getContent()),
        ]);

        $draft = $this->postJson('/api/imports/link', ['url' => 'https://www.tiktok.com/@coach.selam/video/7311111111111111111'])->assertOk()->json('data');

        $this->assertStringContainsString('Caption:', $this->seen->prompt);
        $this->assertStringContainsString('goblet squats 3x12', $this->seen->prompt);
        $this->assertStringStartsWith("\xFF\xD8", $this->seen->jpeg); // the thumbnail, cleaned
        $this->assertSame(['tiktok', 'coach.selam', true], [$draft['source'], $draft['source_author'], $draft['is_workout']]);
        $this->assertSame(
            ['Dumbbell Goblet Squat', 'Barbell Lunges Walking', 'Double Leg Calf Raise'],
            array_map(fn ($e) => $e['exercise']['name'] ?? null, $draft['exercises']),
        );
        $this->assertSame([3, '12', true], [$draft['exercises'][0]['sets'], $draft['exercises'][0]['reps'], $draft['exercises'][0]['amounts_given']]);
        $this->assertFalse($draft['exercises'][1]['amounts_given']); // the app says "we guessed"
        $this->assertSame(0, $this->user->routines()->count()); // a draft, not saved
    }

    public function test_youtube_links_let_the_model_watch_the_video(): void
    {
        Http::fake(['www.youtube.com/oembed*' => Http::response(['title' => '10 min legs', 'author_name' => 'GymTube', 'thumbnail_url' => 'https://i.ytimg.com/x.jpg'])]);

        $this->postJson('/api/imports/link', ['url' => 'https://www.youtube.com/watch?v=abc123'])->assertOk();

        $this->assertSame([['uri' => 'https://www.youtube.com/watch?v=abc123']], $this->seen->files);
        $this->assertSame('', $this->seen->jpeg);
    }

    public function test_a_post_we_cant_read_asks_for_the_caption(): void
    {
        Http::fake(['www.tiktok.com/oembed*' => Http::response([], 404)]);

        $this->postJson('/api/imports/link', ['url' => 'https://www.tiktok.com/@x/video/1'])->assertJsonValidationErrors('caption');

        $this->postJson('/api/imports/link', ['url' => 'https://www.tiktok.com/@x/video/1', 'caption' => 'squats 5x5'])->assertOk();
        $this->assertStringContainsString('squats 5x5', $this->seen->prompt);
    }

    public function test_only_video_platform_links_are_accepted(): void
    {
        $this->postJson('/api/imports/link', ['url' => 'https://evil.example.com/workout'])->assertJsonValidationErrors('url');
        $this->postJson('/api/imports/link', ['url' => 'http://www.tiktok.com/@x/video/1'])->assertJsonValidationErrors('url');
    }

    public function test_a_saved_video_is_watched_then_deleted_from_the_provider(): void
    {
        $uploader = new FakeVideoUploader;
        $this->app->instance(VideoUploader::class, $uploader);

        $draft = $this->post('/api/imports/video', ['video' => UploadedFile::fake()->create('saved.mp4', 2048, 'video/mp4')], ['Accept' => 'application/json'])
            ->assertOk()->json('data');

        $this->assertSame('video', $draft['source']);
        $this->assertSame([['uri' => 'fake://videos/1', 'mime' => 'video/mp4']], $this->seen->files);
        $this->assertSame(['files/fake-1'], $uploader->deleted);
    }

    public function test_the_model_answer_is_checked_and_bounded(): void
    {
        $this->app->instance(VisionModel::class, new FakeVisionModel(['workout' => [
            'is_workout' => true, 'title' => str_repeat('T', 200),
            'exercises' => [
                ['name' => 'RDLs', 'sets' => 99, 'reps' => '; DROP TABLE', 'amounts_given' => true],
                ['name' => '', 'sets' => 3, 'reps' => '10'],
                ['name' => 'Underwater basket weaving', 'sets' => 0, 'reps' => '30s', 'rest_seconds' => 9999],
            ],
        ]]));
        Http::fake(['www.tiktok.com/oembed*' => Http::response(['title' => 'x'])]);

        $draft = $this->postJson('/api/imports/link', ['url' => 'https://www.tiktok.com/@x/video/1'])->assertOk()->json('data');

        $this->assertSame(80, mb_strlen($draft['title']));
        [$rdl, $weird] = $draft['exercises'];
        $this->assertSame(['Barbell Romanian Deadlift (RDL)', 'exact', 10, '10'], [$rdl['exercise']['name'], $rdl['match'], $rdl['sets'], $rdl['reps']]);
        $this->assertSame([null, 'none', 1, '30s', 600], [$weird['exercise'], $weird['match'], $weird['sets'], $weird['reps'], $weird['rest_seconds']]);
    }

    public function test_matching_prefers_the_users_own_exercise_and_skips_custom_copies(): void
    {
        $matcher = app(ExerciseMatcher::class);
        $this->assertSame('Squats', $matcher->match('squats')['exercise']['name']);

        $calf = Exercise::where('name', 'Calf Press Using Leg Press Machine')->first();
        $w = Workout::factory()->for($this->user)->create(['finished_at' => now()]);
        WorkoutExercise::factory()->for($w)->for($calf)->create();
        $this->assertSame('Calf Press Using Leg Press Machine', app(ExerciseMatcher::class)->match('calf', $this->user)['exercise']['name']);
    }

    public function test_a_checked_draft_is_saved_and_started_as_a_workout(): void
    {
        [$goblet, $calf] = [Exercise::where('name', 'Dumbbell Goblet Squat')->first(), Exercise::where('name', 'Double Leg Calf Raise')->first()];

        $routine = $this->postJson('/api/routines', [
            'name' => 'Quick leg day', 'source' => 'tiktok', 'source_url' => 'https://www.tiktok.com/@coach.selam/video/1', 'source_author' => 'coach.selam',
            'exercises' => [
                ['exercise_id' => $goblet->id, 'sets' => 3, 'reps' => '12', 'rest_seconds' => 60],
                ['exercise_id' => $calf->id, 'sets' => 3, 'reps' => 'AMRAP'],
            ],
        ])->assertCreated()->json('data');
        $this->assertSame(['Dumbbell Goblet Squat', 'amrap'], [$routine['exercises'][0]['exercise']['name'], $routine['exercises'][1]['reps']]);

        $workout = $this->postJson("/api/routines/{$routine['id']}/start")->assertCreated()->json('data');
        $this->assertSame('Quick leg day', $workout['name']);
        $this->assertSame([], $workout['exercises']); // added one by one as they're done
        $this->assertSame(['Dumbbell Goblet Squat', 'Double Leg Calf Raise'], array_column(array_column($workout['routine']['exercises'], 'exercise'), 'name'));
        $this->getJson('/api/workouts/active')->assertJsonPath('data.routine.name', 'Quick leg day');

        $this->postJson("/api/routines/{$routine['id']}/start")->assertStatus(409); // one workout at a time
        $this->getJson('/api/routines')->assertJsonCount(1, 'data');
    }

    public function test_routines_need_a_library_exercise_on_every_line_and_stay_private(): void
    {
        $this->postJson('/api/routines', ['name' => 'X', 'source' => 'manual', 'exercises' => [['sets' => 3, 'reps' => '10']]])
            ->assertJsonValidationErrors('exercises.0.exercise_id');

        $theirs = User::factory()->create()->routines()->create(['name' => 'Theirs', 'source' => 'manual']);
        $this->postJson("/api/routines/{$theirs->id}/start")->assertNotFound();
        $this->deleteJson("/api/routines/{$theirs->id}")->assertNotFound();
    }
}
