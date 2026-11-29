<?php

namespace Database\Seeders;

use App\Enums\Role;
use App\Models\Profile;
use App\Models\TrainerClient;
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

    /** A client the demo trainer already coaches, so their list isn't empty. */
    public const DEMO_CLIENT_PHONE = '+251911000002';

    /** Every demo account, for demo:reset. */
    public const DEMO_PHONES = [self::DEMO_PHONE, self::DEMO_TRAINER_PHONE, self::DEMO_CLIENT_PHONE];

    /**
     * A demo account for local development, with two months of history:
     * phone +251 911 000 000, PIN 258036 (UserFactory::PIN).
     * Safe to run again.
     */
    public function run(): void
    {
        $this->call(ExerciseSeeder::class);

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

        $trainer = User::where('phone', self::DEMO_TRAINER_PHONE)->first()
            ?? User::factory()->create([
                'name' => 'Coach Selam',
                'phone' => self::DEMO_TRAINER_PHONE,
                'role' => Role::Trainer,
                'trainer_code' => self::DEMO_TRAINER_CODE,
                'timezone' => 'Africa/Addis_Ababa',
            ]);
        $this->seedClient($trainer);

        $this->command?->info('Demo login: '.self::DEMO_PHONE.' / PIN '.UserFactory::PIN);
        $this->command?->info('Demo trainer: '.self::DEMO_TRAINER_PHONE.' / PIN '.UserFactory::PIN.' (code '.self::DEMO_TRAINER_CODE.')');
    }

    /** Hana, already coached by Selam, with a short chat and nothing shared yet. */
    private function seedClient(User $trainer): void
    {
        if (User::where('phone', self::DEMO_CLIENT_PHONE)->exists()) {
            return;
        }
        $hana = User::factory()->create([
            'name' => 'Hana Girma',
            'phone' => self::DEMO_CLIENT_PHONE,
            'timezone' => 'Africa/Addis_Ababa',
        ]);
        Profile::factory()->for($hana)->create();
        $link = TrainerClient::create(['trainer_id' => $trainer->id, 'client_id' => $hana->id]);

        $start = now()->subDays(2)->setTime(7, 30);
        foreach ([
            [$hana, 'Selam! My friend said you\'re the one to fix my squat 😅', 0],
            [$trainer, 'Ha, I\'ll do my best. Film one set from the side and we\'ll look at it together.', 25],
            [$hana, 'Deal. Also: is it normal to be this sore after leg day?', 60 * 24],
            [$trainer, 'Totally normal for the first couple of weeks. Walk, drink water, eat some protein. Shiro counts 😉', 60 * 24 + 40],
        ] as [$from, $body, $minutes]) {
            $m = $link->messages()->create(['sender_id' => $from->id, 'body' => $body, 'read_at' => $start->copy()->addMinutes($minutes + 5)]);
            $m->forceFill(['created_at' => $start->copy()->addMinutes($minutes)])->save();
        }
    }
}
