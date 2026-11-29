<?php

namespace Database\Seeders;

use App\Enums\Role;
use App\Models\Profile;
use App\Models\User;
use Database\Factories\UserFactory;
use Illuminate\Database\Console\Seeds\WithoutModelEvents;
use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    use WithoutModelEvents;

    public const DEMO_PHONE = '+251911000000';

    /** A demo trainer for the trainer chat, same PIN. Clients connect with this code. */
    public const DEMO_TRAINER_PHONE = '+251911000001';

    public const DEMO_TRAINER_CODE = 'CAPO-GYM2ET';

    /**
     * A demo account for local development, with two months of history:
     * phone +251 911 000 000, PIN 258036 (UserFactory::PIN).
     * Safe to run again.
     */
    public function run(): void
    {
        $demo = User::where('phone', self::DEMO_PHONE)->first()
            ?? User::factory()->create([
                'name' => 'Demo Lifter',
                'phone' => self::DEMO_PHONE,
                'timezone' => 'Africa/Addis_Ababa',
            ]);

        if ($demo->profile()->doesntExist()) {
            Profile::factory()->for($demo)->create(['created_at' => now()->subDays(DemoProgressSeeder::DAYS)]);
        }

        $this->call([FoodSeeder::class, DemoProgressSeeder::class]);

        User::where('phone', self::DEMO_TRAINER_PHONE)->exists()
            || User::factory()->create([
                'name' => 'Coach Selam',
                'phone' => self::DEMO_TRAINER_PHONE,
                'role' => Role::Trainer,
                'trainer_code' => self::DEMO_TRAINER_CODE,
                'timezone' => 'Africa/Addis_Ababa',
            ]);

        $this->command?->info('Demo login: '.self::DEMO_PHONE.' / PIN '.UserFactory::PIN);
        $this->command?->info('Demo trainer: '.self::DEMO_TRAINER_PHONE.' / PIN '.UserFactory::PIN.' (code '.self::DEMO_TRAINER_CODE.')');
    }
}
