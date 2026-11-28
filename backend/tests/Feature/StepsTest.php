<?php

namespace Tests\Feature;

use App\Models\DailySteps;
use App\Models\Profile;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class StepsTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo('2026-11-28 12:00:00');
        $this->user = User::factory()->create();
        Profile::factory()->for($this->user)->create(['daily_step_goal' => 8000]);
        Sanctum::actingAs($this->user);
    }

    public function test_every_day_of_the_chart_is_listed_even_without_data(): void
    {
        foreach ([0 => 9000, 1 => 8500, 2 => 3000, 20 => 20000] as $ago => $steps) {
            DailySteps::factory()->for($this->user)->create(['date' => now()->subDays($ago)->toDateString(), 'steps' => $steps]);
        }

        $this->getJson('/api/steps?days=7')
            ->assertOk()
            ->assertJsonCount(7, 'data')
            ->assertJsonPath('data.0', ['date' => '2026-11-22', 'steps' => null])
            ->assertJsonPath('data.6', ['date' => '2026-11-28', 'steps' => 9000])
            ->assertJsonPath('summary.goal', 8000)
            ->assertJsonPath('summary.today', 9000)
            ->assertJsonPath('summary.streak', 2)
            ->assertJsonPath('summary.days_hit_goal', 2)
            ->assertJsonPath('summary.average', 6833)
            ->assertJsonPath('summary.best', ['date' => '2026-11-28', 'steps' => 9000]);
    }

    public function test_typed_steps_and_health_sync(): void
    {
        $this->putJson('/api/steps/2026-11-27', ['steps' => 7000])->assertCreated();
        $this->postJson('/api/steps/sync', ['entries' => [
            ['date' => '2026-11-27', 'value' => 6500],
            ['date' => '2026-11-28', 'value' => 4200],
        ]])->assertJson(['synced' => 1, 'kept_manual' => 1]);

        // Later the same day the phone has counted more.
        $this->postJson('/api/steps/sync', ['entries' => [['date' => '2026-11-28', 'value' => 11000]]])->assertOk();

        $this->assertSame([7000, 11000], $this->user->dailySteps()->orderBy('date')->pluck('steps')->all());
    }

    public function test_the_daily_goal_can_change(): void
    {
        $this->putJson('/api/steps/goal', ['daily_step_goal' => 10000])
            ->assertOk()
            ->assertJsonPath('data.daily_step_goal', 10000);
        $this->putJson('/api/steps/goal', ['daily_step_goal' => 50])->assertJsonValidationErrors('daily_step_goal');

        $this->getJson('/api/steps')->assertJsonPath('summary.goal', 10000);
    }
}
