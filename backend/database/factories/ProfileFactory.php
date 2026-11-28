<?php

namespace Database\Factories;

use App\Enums\ExperienceLevel;
use App\Enums\Goal;
use App\Enums\Sex;
use App\Models\Profile;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Profile>
 */
class ProfileFactory extends Factory
{
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'sex' => fake()->randomElement(Sex::cases()),
            'birth_date' => fake()->dateTimeBetween('-60 years', '-18 years')->format('Y-m-d'),
            'height_cm' => fake()->numberBetween(155, 195),
            'start_weight_kg' => fake()->numberBetween(55, 110),
            'target_weight_kg' => null,
            'goal' => fake()->randomElement(Goal::cases()),
            'experience' => fake()->randomElement(ExperienceLevel::cases()),
            'training_days' => [1, 3, 5],
        ];
    }
}
