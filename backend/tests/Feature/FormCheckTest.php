<?php

namespace Tests\Feature;

use App\Models\Exercise;
use App\Models\User;
use App\Vision\Providers\FakeVideoUploader;
use App\Vision\Providers\FakeVisionModel;
use App\Vision\VideoUploader;
use App\Vision\VisionException;
use App\Vision\VisionModel;
use App\Vision\VisionRequest;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class FormCheckTest extends TestCase
{
    use RefreshDatabase;

    private Exercise $squat;

    private FakeVideoUploader $uploader;

    protected function setUp(): void
    {
        parent::setUp();
        Sanctum::actingAs(User::factory()->create());
        $this->squat = Exercise::factory()->create(['name' => 'Barbell Full Squat']);
        $this->uploader = new FakeVideoUploader;
        $this->app->instance(VideoUploader::class, $this->uploader);
    }

    private function check(array $extra = []): TestResponse
    {
        return $this->post('/api/form-checks', [
            'video' => UploadedFile::fake()->create('set.mov', 4096, 'video/quicktime'),
            'exercise_id' => $this->squat->id,
            'consent' => '1',
            ...$extra,
        ], ['Accept' => 'application/json']);
    }

    public function test_feedback_comes_back_and_the_video_is_deleted_from_the_provider(): void
    {
        $seen = null;
        $this->app->instance(VisionModel::class, new FakeVisionModel(['form' => function (VisionRequest $r) use (&$seen) {
            $seen = $r;

            return FakeVisionModel::DEFAULTS['form'];
        }]));

        $data = $this->check()->assertOk()->json('data');

        $this->assertSame([true, 5], [$data['can_see_exercise'], $data['reps_seen']]);
        $this->assertSame(['Feet stay planted', 'Controlled lowering'], $data['good']);
        $this->assertSame('Keep your chest up at the bottom', $data['fixes'][0]['cue']);
        $this->assertStringContainsString('The exercise is: Barbell Full Squat.', $seen->prompt);
        $this->assertSame('video/quicktime', $seen->files[0]['mime']);
        $this->assertSame(['files/fake-1'], $this->uploader->deleted);
    }

    public function test_it_never_runs_without_consent(): void
    {
        $this->check(['consent' => '0'])->assertJsonValidationErrors('consent');
        $this->assertSame([], $this->uploader->uploaded);
    }

    public function test_comments_about_the_body_are_removed_in_code(): void
    {
        $this->app->instance(VisionModel::class, new FakeVisionModel(['form' => [
            'can_see_exercise' => true, 'matches_exercise' => true, 'reps_seen' => 3,
            'summary' => 'Good depth on every rep.',
            'good' => ['Good depth', 'You could lose weight to squat deeper', 'Nice physique'],
            'fixes' => [['cue' => 'Brace before each rep', 'why' => 'A stiff trunk protects your back.'], ['cue' => 'Your belly gets in the way', 'why' => 'x']],
            'stop_signs' => ['Lower back rounds at the bottom: drop the weight and ask a coach.'],
        ]]));

        $data = $this->check()->assertOk()->json('data');

        $this->assertSame(['Good depth'], $data['good']);
        $this->assertSame(['Brace before each rep'], array_column($data['fixes'], 'cue'));
        $this->assertSame(['Lower back rounds at the bottom: drop the weight and ask a coach.'], $data['stop_signs']);
    }

    public function test_a_video_that_doesnt_show_the_exercise_gets_no_tips(): void
    {
        $this->app->instance(VisionModel::class, new FakeVisionModel(['form' => [
            'can_see_exercise' => false, 'matches_exercise' => false, 'summary' => 'A ceiling.', 'good' => ['x'], 'fixes' => [], 'stop_signs' => [],
        ]]));

        $data = $this->check()->assertOk()->json('data');
        $this->assertSame([false, null, []], [$data['can_see_exercise'], $data['summary'], $data['good']]);
    }

    public function test_the_video_is_deleted_even_when_the_model_fails(): void
    {
        $this->app->instance(VisionModel::class, new FakeVisionModel(['form' => fn () => throw VisionException::busy()]));

        $this->check()->assertStatus(429)->assertJsonPath('reason', 'busy');
        $this->assertSame(['files/fake-1'], $this->uploader->deleted);
    }

    public function test_only_videos_up_to_50_mb(): void
    {
        $this->check(['video' => UploadedFile::fake()->create('set.mp4', 60_000, 'video/mp4')])->assertJsonValidationErrors('video');
        $this->check(['video' => UploadedFile::fake()->image('set.jpg')])->assertJsonValidationErrors('video');
    }
}
