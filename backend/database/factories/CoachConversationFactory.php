<?php

namespace Database\Factories;

use App\Models\CoachConversation;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<CoachConversation> */
class CoachConversationFactory extends Factory
{
    public function definition(): array
    {
        return ['user_id' => User::factory(), 'title' => null];
    }
}
