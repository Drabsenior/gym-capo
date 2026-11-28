<?php

namespace Database\Factories;

use App\Models\Exercise;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Exercise>
 */
class ExerciseFactory extends Factory
{
    public function definition(): array
    {
        return [
            'name' => ucwords(fake()->unique()->words(3, true)),
            'category' => fake()->randomElement(['Chest', 'Back', 'Legs', 'Shoulders', 'Arms', 'Abs']),
            'primary_muscles' => ['Pectoralis major'],
            'secondary_muscles' => [],
            'equipment' => ['Barbell'],
            'description' => fake()->sentence(),
            'license' => 'CC-BY-SA 4',
            'license_author' => fake()->userName(),
        ];
    }
}
