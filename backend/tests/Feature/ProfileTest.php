<?php

namespace Tests\Feature;

use App\Models\Profile;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ProfileTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        // Freeze "now" so age and the 16+ rule don't drift with the calendar.
        Carbon::setTestNow('2026-11-28');
    }

    private function payload(array $overrides = []): array
    {
        return [
            'sex' => 'male',
            'birth_date' => '1998-05-20',
            'height_cm' => 178,
            'start_weight_kg' => 84.5,
            'target_weight_kg' => 78,
            'goal' => 'lose_fat',
            'experience' => 'beginner',
            'training_days' => [5, 1, 3],
            ...$overrides,
        ];
    }

    public function test_guests_cannot_read_or_write_profiles(): void
    {
        $this->getJson('/api/me')->assertUnauthorized();
        $this->putJson('/api/me/profile', $this->payload())->assertUnauthorized();
    }

    public function test_first_save_creates_the_profile(): void
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);

        $this->putJson('/api/me/profile', $this->payload())
            ->assertCreated()
            ->assertJsonPath('data.age', 28)
            ->assertJsonPath('data.start_weight_kg', 84.5)
            ->assertJsonPath('data.goal', 'lose_fat')
            ->assertJsonPath('data.training_days', [1, 3, 5])
            ->assertJsonPath('data.training_days_per_week', 3);

        $this->assertDatabaseHas('profiles', ['user_id' => $user->id, 'goal' => 'lose_fat']);
    }

    public function test_saving_again_updates_the_same_row(): void
    {
        $user = User::factory()->create();
        Profile::factory()->for($user)->create(['goal' => 'lose_fat']);
        Sanctum::actingAs($user);

        $this->putJson('/api/me/profile', $this->payload(['goal' => 'build_muscle']))
            ->assertOk()
            ->assertJsonPath('data.goal', 'build_muscle');

        $this->assertSame(1, Profile::where('user_id', $user->id)->count());
    }

    public function test_me_includes_the_profile(): void
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);

        $this->getJson('/api/me')->assertJsonPath('data.profile', null);

        Profile::factory()->for($user)->create(['training_days' => [2, 4]]);

        $this->getJson('/api/me')->assertJsonPath('data.profile.training_days', [2, 4]);
    }

    public function test_it_validates_each_field(): void
    {
        Sanctum::actingAs(User::factory()->create());

        $this->putJson('/api/me/profile', $this->payload([
            'sex' => 'robot',
            'birth_date' => '2015-01-01',
            'height_cm' => 20,
            'goal' => 'get_huge',
            'training_days' => [],
        ]))->assertJsonValidationErrors([
            'sex', 'birth_date', 'height_cm', 'goal', 'training_days',
        ]);

        $this->putJson('/api/me/profile', $this->payload(['training_days' => [1, 1, 8]]))
            ->assertJsonValidationErrors(['training_days.0', 'training_days.2']);
    }

    public function test_target_weight_cannot_be_below_a_healthy_bmi(): void
    {
        Sanctum::actingAs(User::factory()->create());

        // 178 cm: 18.5 × 1.78² = 58.6, so the floor is 59 kg.
        $this->putJson('/api/me/profile', $this->payload(['target_weight_kg' => 55]))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['target_weight_kg' => 'Choose 59 kg or more']);

        $this->putJson('/api/me/profile', $this->payload(['target_weight_kg' => 59]))
            ->assertCreated();
    }

    public function test_target_weight_is_optional(): void
    {
        Sanctum::actingAs(User::factory()->create());

        $this->putJson('/api/me/profile', $this->payload(['target_weight_kg' => null]))
            ->assertCreated()
            ->assertJsonPath('data.target_weight_kg', null);
    }
}
