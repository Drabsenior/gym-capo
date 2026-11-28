<?php

namespace Database\Factories;

use App\Enums\MilestoneType;
use App\Models\Milestone;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Milestone> */
class MilestoneFactory extends Factory
{
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'type' => MilestoneType::Workouts,
            'target' => 10,
            'baseline' => 0,
        ];
    }
}
