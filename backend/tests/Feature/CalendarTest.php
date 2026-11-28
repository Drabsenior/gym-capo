<?php

namespace Tests\Feature;

use App\Models\DailySteps;
use App\Models\Exercise;
use App\Models\Milestone;
use App\Models\Profile;
use App\Models\User;
use App\Models\WeighIn;
use App\Models\Workout;
use App\Models\WorkoutExercise;
use App\Models\WorkoutSet;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class CalendarTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo('2026-11-28 12:00:00');
        $this->user = User::factory()->create(['timezone' => 'Africa/Addis_Ababa']);
        Profile::factory()->for($this->user)->create(['training_days' => [1, 3, 5], 'created_at' => '2026-11-01 08:00:00']);
        Sanctum::actingAs($this->user);
    }

    private function workout(string $startUtc, string $name = 'Push day'): Workout
    {
        $workout = Workout::factory()->for($this->user)->create([
            'name' => $name,
            'started_at' => $startUtc,
            'finished_at' => now()->parse($startUtc)->addMinutes(50),
        ]);
        $entry = WorkoutExercise::factory()->for($workout)->for(Exercise::factory()->state(['name' => 'Bench Press']))->create();
        WorkoutSet::factory()->for($entry, 'workoutExercise')->create(['weight_kg' => 60, 'reps' => 8]);

        return $workout;
    }

    public function test_a_month_groups_everything_by_the_users_local_day(): void
    {
        // 22:30 UTC on Oct 31 is 01:30 on Nov 1 in Addis Ababa.
        $lateNight = $this->workout('2026-10-31 22:30:00', 'Midnight madness');
        $this->workout('2026-11-30 21:30:00', 'Too late'); // Dec 1, local
        $this->workout('2026-11-10 06:00:00');
        WeighIn::factory()->for($this->user)->create(['date' => '2026-11-10', 'weight_kg' => 81.5]);
        DailySteps::factory()->for($this->user)->create(['date' => '2026-11-11', 'steps' => 9001]);
        Milestone::factory()->for($this->user)->create(['target' => 5, 'achieved_at' => '2026-11-10 07:00:00']);
        Workout::factory()->for($this->user)->create(['started_at' => '2026-11-12 06:00:00']); // unfinished: hidden

        $this->getJson('/api/calendar?month=2026-11')
            ->assertOk()
            ->assertJsonPath('data.training_days', [1, 3, 5])
            ->assertJsonCount(3, 'data.days')
            ->assertJsonPath('data.days.0.date', '2026-11-01')
            ->assertJsonPath('data.days.0.workouts.0.id', $lateNight->id)
            ->assertJsonPath('data.days.1.date', '2026-11-10')
            ->assertJsonPath('data.days.1.weight_kg', 81.5)
            ->assertJsonPath('data.days.1.workouts.0.volume_kg', 480)
            ->assertJsonPath('data.days.1.milestones.0.title', '5 workouts done')
            ->assertJsonPath('data.days.2', [
                'date' => '2026-11-11', 'workouts' => [], 'weight_kg' => null, 'steps' => 9001, 'milestones' => [],
            ]);

        $this->getJson('/api/calendar?month=nov')->assertJsonValidationErrors('month');
    }

    public function test_the_phone_calendar_subscribes_to_a_secret_feed(): void
    {
        $this->workout('2026-11-10 06:00:00', 'Push, pull; and legs');

        $link = $this->getJson('/api/calendar/link')->assertOk()->json('data');
        $this->assertStringStartsWith('webcal://', $link['webcal_url']);
        // Asking again gives the same address (the subscription keeps working).
        $this->assertSame($link['url'], $this->getJson('/api/calendar/link')->json('data.url'));

        $this->app['auth']->forgetGuards(); // the calendar app has no login
        $response = $this->get($link['url'])->assertOk();

        $this->assertStringStartsWith('text/calendar', $response->headers->get('Content-Type'));
        $ics = $response->getContent();
        $this->assertStringContainsString("BEGIN:VCALENDAR\r\n", $ics);
        $this->assertStringContainsString("RRULE:FREQ=WEEKLY;BYDAY=MO,WE,FR\r\n", $ics);
        $this->assertStringContainsString("DTSTART;VALUE=DATE:20261102\r\n", $ics); // first Monday after sign-up
        $this->assertStringContainsString("DTSTART:20261110T060000Z\r\n", $ics);
        $this->assertStringContainsString('SUMMARY:🏋️ Push\, pull\; and legs', $ics);
        $this->assertStringContainsString('Bench Press: 1 sets\, top 60 kg', $ics);

        foreach (explode("\r\n", $ics) as $line) {
            $this->assertLessThanOrEqual(75, strlen($line), "Unfolded line: {$line}");
            $this->assertTrue(mb_check_encoding($line, 'UTF-8'), 'A fold split a character');
        }
    }

    public function test_resetting_the_link_kills_the_old_one(): void
    {
        $old = $this->getJson('/api/calendar/link')->json('data.url');
        $new = $this->postJson('/api/calendar/link/reset')->assertOk()->json('data.url');

        $this->assertNotSame($old, $new);
        $this->get($old)->assertNotFound();
        $this->get($new)->assertOk();
    }
}
