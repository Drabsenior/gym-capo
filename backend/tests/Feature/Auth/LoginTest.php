<?php

namespace Tests\Feature\Auth;

use App\Http\Controllers\Auth\AuthController;
use App\Models\Profile;
use App\Models\User;
use Database\Factories\UserFactory;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class LoginTest extends TestCase
{
    use RefreshDatabase;

    private function attempt(string $pin, string $phone = '+251912345678')
    {
        return $this->postJson('/api/auth/login', [
            'phone' => $phone,
            'pin' => $pin,
            'device_name' => 'iPhone',
        ]);
    }

    public function test_it_logs_in_with_the_right_pin(): void
    {
        $user = User::factory()->create(['phone' => '+251912345678']);
        Profile::factory()->for($user)->create();

        $this->attempt(UserFactory::PIN, '+251 912 345 678')
            ->assertOk()
            ->assertJsonPath('data.id', $user->id)
            ->assertJsonStructure(['token', 'data' => ['profile' => ['goal', 'age', 'training_days']]]);
    }

    public function test_wrong_pin_and_unknown_phone_get_the_same_error(): void
    {
        User::factory()->create(['phone' => '+251912345678']);

        $wrongPin = $this->attempt('000001');
        $unknownPhone = $this->attempt('000001', '+251900000000');

        $wrongPin->assertUnprocessable()->assertJsonValidationErrors('pin');
        $this->assertSame($wrongPin->json('errors'), $unknownPhone->json('errors'));
    }

    public function test_a_phone_is_locked_after_too_many_wrong_pins(): void
    {
        User::factory()->create(['phone' => '+251912345678']);

        for ($i = 0; $i < AuthController::MAX_PIN_ATTEMPTS; $i++) {
            $this->attempt('000001')->assertUnprocessable();
        }

        // Locked: even the right PIN is refused until the lock expires.
        $this->attempt(UserFactory::PIN)
            ->assertTooManyRequests()
            ->assertJsonValidationErrors(['pin' => 'Too many wrong PINs']);

        $this->travel(AuthController::LOCKOUT_SECONDS + 1)->seconds();

        $this->attempt(UserFactory::PIN)->assertOk();
    }

    public function test_a_successful_login_resets_the_failure_count(): void
    {
        User::factory()->create(['phone' => '+251912345678']);

        for ($i = 0; $i < AuthController::MAX_PIN_ATTEMPTS - 1; $i++) {
            $this->attempt('000001');
        }
        $this->attempt(UserFactory::PIN)->assertOk();

        $this->attempt('000001')->assertUnprocessable(); // not locked
    }

    public function test_requests_are_rate_limited_per_phone_and_ip(): void
    {
        for ($i = 0; $i < 10; $i++) {
            $this->attempt('000001', '+251900000000');
        }

        $this->attempt('000001', '+251900000000')->assertTooManyRequests();
    }
}
