<?php

namespace Database\Factories;

use App\Enums\Role;
use App\Models\User;
use App\Trainer\TrainerCode;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

/**
 * @extends Factory<User>
 */
class UserFactory extends Factory
{
    /** Every factory user signs in with this PIN. */
    public const PIN = '258036';

    protected static ?string $pinHash;

    public function definition(): array
    {
        return [
            'name' => fake()->name(),
            'phone' => '+2519'.fake()->unique()->numerify('########'),
            'pin' => static::$pinHash ??= Hash::make(self::PIN),
            'remember_token' => Str::random(10),
        ];
    }

    public function trainer(): static
    {
        return $this->state(fn () => ['role' => Role::Trainer, 'trainer_code' => TrainerCode::generate()]);
    }
}
