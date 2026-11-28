<?php

namespace Database\Factories;

use App\Enums\TrackerSource;
use App\Models\DailySteps;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<DailySteps> */
class DailyStepsFactory extends Factory
{
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'date' => fake()->unique()->dateTimeBetween('-60 days')->format('Y-m-d'),
            'steps' => fake()->numberBetween(2000, 15000),
            'source' => TrackerSource::Health,
        ];
    }
}
