<?php

namespace Database\Factories;

use App\Enums\TrackerSource;
use App\Models\User;
use App\Models\WeighIn;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<WeighIn> */
class WeighInFactory extends Factory
{
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'date' => fake()->unique()->dateTimeBetween('-60 days')->format('Y-m-d'),
            'weight_kg' => fake()->randomFloat(1, 60, 100),
            'source' => TrackerSource::Manual,
        ];
    }
}
