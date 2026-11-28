<?php

namespace Tests\Feature\Auth;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class RegisterTest extends TestCase
{
    use RefreshDatabase;

    private function payload(array $overrides = []): array
    {
        return [
            'name' => 'Abel',
            'phone' => '+251 91 234 5678',
            'pin' => '258036',
            'pin_confirmation' => '258036',
            'device_name' => 'Pixel 8',
            ...$overrides,
        ];
    }

    public function test_it_creates_an_account_and_returns_a_token(): void
    {
        $response = $this->postJson('/api/auth/register', $this->payload());

        $response->assertCreated()
            ->assertJsonPath('data.phone', '+251912345678')
            ->assertJsonPath('data.profile', null)
            ->assertJsonStructure(['data' => ['id', 'name', 'phone'], 'token'])
            ->assertJsonMissingPath('data.pin');

        $user = User::firstWhere('phone', '+251912345678');
        $this->assertNotSame('258036', $user->pin, 'PIN must be stored hashed');
        $this->assertSame('Pixel 8', $user->tokens()->first()->name);
    }

    public function test_the_returned_token_works(): void
    {
        $token = $this->postJson('/api/auth/register', $this->payload())->json('token');

        $this->withToken($token)->getJson('/api/me')
            ->assertOk()
            ->assertJsonPath('data.phone', '+251912345678');
    }

    public function test_a_phone_number_can_only_register_once_however_it_is_typed(): void
    {
        User::factory()->create(['phone' => '+251912345678']);

        $this->postJson('/api/auth/register', $this->payload(['phone' => '+251-912-345-678']))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['phone' => 'already has an account']);
    }

    public function test_it_rejects_incomplete_phone_numbers(): void
    {
        $this->postJson('/api/auth/register', $this->payload(['phone' => '0912345678']))
            ->assertJsonValidationErrors('phone');
    }

    public function test_it_rejects_guessable_or_mismatched_pins(): void
    {
        foreach (['111111', '123456', '987654', '12345', 'abcdef'] as $pin) {
            $this->postJson('/api/auth/register', $this->payload([
                'pin' => $pin,
                'pin_confirmation' => $pin,
            ]))->assertJsonValidationErrors('pin');
        }

        $this->postJson('/api/auth/register', $this->payload(['pin_confirmation' => '258037']))
            ->assertJsonValidationErrors(['pin' => 'don\'t match']);
    }

    public function test_extra_fields_are_ignored(): void
    {
        $this->postJson('/api/auth/register', $this->payload(['id' => 999]))->assertCreated();

        $this->assertNull(User::find(999));
    }
}
