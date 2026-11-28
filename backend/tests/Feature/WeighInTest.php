<?php

namespace Tests\Feature;

use App\Models\Profile;
use App\Models\User;
use App\Models\WeighIn;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class WeighInTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo('2026-11-28 12:00:00');
        $this->user = User::factory()->create();
        Profile::factory()->for($this->user)->create(['start_weight_kg' => 84, 'target_weight_kg' => 78, 'height_cm' => 180]);
        Sanctum::actingAs($this->user);
    }

    public function test_one_weigh_in_per_day_and_a_second_replaces_it(): void
    {
        $this->putJson('/api/weigh-ins/2026-11-28', ['weight_kg' => 82.4])
            ->assertCreated()
            ->assertJsonPath('data.weight_kg', 82.4)
            ->assertJsonPath('data.source', 'manual')
            ->assertJsonPath('milestones_achieved', []);

        $this->putJson('/api/weigh-ins/2026-11-28', ['weight_kg' => 82.1])->assertOk();

        $this->assertSame(1, $this->user->weighIns()->count());
        $this->assertSame(82.1, $this->user->weighIns()->first()->weight_kg);
    }

    public function test_the_future_is_measured_in_the_users_timezone(): void
    {
        // 23:30 UTC on the 28th is already the 29th in Addis Ababa (UTC+3).
        $this->travelTo('2026-11-28 23:30:00');

        $this->putJson('/api/weigh-ins/2026-11-29', ['weight_kg' => 82])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['date' => "hasn't happened yet"]);

        $this->withHeader('X-Timezone', 'Africa/Addis_Ababa')
            ->putJson('/api/weigh-ins/2026-11-29', ['weight_kg' => 82])
            ->assertCreated();
        $this->assertSame('Africa/Addis_Ababa', $this->user->refresh()->timezone);
    }

    public function test_a_bad_timezone_header_is_ignored(): void
    {
        $this->withHeader('X-Timezone', 'Mars/Olympus_Mons')->getJson('/api/weigh-ins')->assertOk();

        $this->assertSame('UTC', $this->user->refresh()->timezone);
    }

    public function test_weights_out_of_range_are_rejected(): void
    {
        $this->putJson('/api/weigh-ins/2026-11-28', ['weight_kg' => 12])->assertJsonValidationErrors('weight_kg');
        $this->putJson('/api/weigh-ins/2026-11-28', [])->assertJsonValidationErrors('weight_kg');
    }

    public function test_the_chart_gets_points_with_a_trend_and_a_summary(): void
    {
        foreach ([28 => 84, 21 => 83.5, 14 => 83, 7 => 82.5, 0 => 82] as $ago => $kg) {
            WeighIn::factory()->for($this->user)->create(['date' => now()->subDays($ago)->toDateString(), 'weight_kg' => $kg]);
        }
        WeighIn::factory()->create(['date' => '2026-11-28', 'weight_kg' => 150]); // someone else

        $this->getJson('/api/weigh-ins?days=14')
            ->assertOk()
            ->assertJsonCount(2, 'data') // 7 and 0 days ago; older ones only feed the trend
            ->assertJsonPath('data.1', ['date' => '2026-11-28', 'weight_kg' => 82, 'trend_kg' => 82])
            ->assertJsonPath('summary.start_kg', 84)
            ->assertJsonPath('summary.target_kg', 78)
            ->assertJsonPath('summary.weekly_rate_kg', -0.5)
            ->assertJsonPath('summary.pace', 'on_track');
    }

    public function test_health_sync_upserts_but_never_overwrites_a_typed_weight(): void
    {
        $this->putJson('/api/weigh-ins/2026-11-27', ['weight_kg' => 81])->assertCreated();

        $sync = fn (array $entries) => $this->postJson('/api/weigh-ins/sync', ['entries' => $entries]);

        $sync([
            ['date' => '2026-11-26', 'value' => 81.6],
            ['date' => '2026-11-27', 'value' => 99],
            ['date' => '2026-11-28', 'value' => 80.9],
        ])->assertOk()->assertJson(['synced' => 2, 'kept_manual' => 1]);

        // Syncing again updates instead of duplicating.
        $sync([['date' => '2026-11-28', 'value' => 80.7]])->assertOk();

        $weights = $this->user->weighIns()->orderBy('date')->get();
        $this->assertSame([81.6, 81.0, 80.7], $weights->pluck('weight_kg')->all());
        $this->assertSame(['health', 'manual', 'health'], $weights->pluck('source.value')->all());
    }

    public function test_sync_rejects_duplicate_and_future_dates(): void
    {
        $this->postJson('/api/weigh-ins/sync', ['entries' => [
            ['date' => '2026-11-20', 'value' => 80],
            ['date' => '2026-11-20', 'value' => 81],
            ['date' => '2026-12-25', 'value' => 81],
        ]])->assertJsonValidationErrors(['entries.0.date', 'entries.2.date']);
    }

    public function test_a_weigh_in_can_be_deleted(): void
    {
        $this->putJson('/api/weigh-ins/2026-11-28', ['weight_kg' => 82])->assertCreated();
        $this->deleteJson('/api/weigh-ins/2026-11-28')->assertNoContent();

        $this->assertSame(0, $this->user->weighIns()->count());
    }
}
