<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class LifestyleChangeTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo('2026-11-28 12:00:00');
        Sanctum::actingAs(User::factory()->create());
    }

    public function test_start_and_stop_a_supplement(): void
    {
        $id = $this->postJson('/api/lifestyle-changes', [
            'kind' => 'supplement', 'name' => 'Creatine', 'dose' => '5 g a day', 'started_on' => '2026-11-01',
        ])->assertCreated()->assertJsonPath('data.active', true)->json('data.id');

        $this->patchJson("/api/lifestyle-changes/{$id}", ['stopped_on' => '2026-10-30'])
            ->assertJsonValidationErrors(['stopped_on' => "can't stop before it started"]);
        $this->patchJson("/api/lifestyle-changes/{$id}", ['stopped_on' => '2026-11-28'])
            ->assertOk()
            ->assertJsonPath('data.active', false);
    }

    public function test_active_changes_come_first(): void
    {
        $this->postJson('/api/lifestyle-changes', ['kind' => 'diet', 'name' => 'Tsom (fasting)', 'started_on' => '2026-11-25']);
        $old = $this->postJson('/api/lifestyle-changes', ['kind' => 'supplement', 'name' => 'Vitamin D', 'started_on' => '2026-09-01'])->json('data.id');
        $this->patchJson("/api/lifestyle-changes/{$old}", ['stopped_on' => '2026-10-01']);
        $this->postJson('/api/lifestyle-changes', ['kind' => 'supplement', 'name' => 'Whey', 'started_on' => '2026-10-15']);

        $this->getJson('/api/lifestyle-changes')
            ->assertJsonPath('data.*.name', ['Tsom (fasting)', 'Whey', 'Vitamin D']);
    }

    public function test_changes_are_private_and_dates_are_checked(): void
    {
        $theirs = User::factory()->create()->lifestyleChanges()->create(['kind' => 'diet', 'name' => 'x', 'started_on' => '2026-11-01']);
        $this->patchJson("/api/lifestyle-changes/{$theirs->id}", ['stopped_on' => '2026-11-02'])->assertNotFound();
        $this->deleteJson("/api/lifestyle-changes/{$theirs->id}")->assertNotFound();

        $this->postJson('/api/lifestyle-changes', ['kind' => 'supplement', 'name' => 'x', 'started_on' => '2026-12-25'])
            ->assertJsonValidationErrors('started_on');
        $this->postJson('/api/lifestyle-changes', ['kind' => 'magic', 'name' => 'x', 'started_on' => '2026-11-25'])
            ->assertJsonValidationErrors('kind');
    }
}
