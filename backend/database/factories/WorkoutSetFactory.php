<?php

namespace Database\Factories;

use App\Models\WorkoutExercise;
use App\Models\WorkoutSet;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<WorkoutSet>
 */
class WorkoutSetFactory extends Factory
{
    public function definition(): array
    {
        return [
            'workout_exercise_id' => WorkoutExercise::factory(),
            'position' => 1,
            'weight_kg' => 60,
            'reps' => 8,
            'is_warmup' => false,
            'rest_seconds' => 90,
            'completed_at' => now(),
        ];
    }
}
