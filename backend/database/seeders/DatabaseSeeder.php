<?php

namespace Database\Seeders;

use App\Models\Profile;
use App\Models\User;
use Database\Factories\UserFactory;
use Illuminate\Database\Console\Seeds\WithoutModelEvents;
use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    use WithoutModelEvents;

    /**
     * A demo account for local development:
     * phone +251 911 000 000, PIN 258036 (UserFactory::PIN).
     */
    public function run(): void
    {
        $demo = User::factory()->create([
            'name' => 'Demo Lifter',
            'phone' => '+251911000000',
        ]);

        Profile::factory()->for($demo)->create();

        $this->command?->info('Demo login: +251911000000 / PIN '.UserFactory::PIN);
    }
}
