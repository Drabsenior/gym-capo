<?php

namespace App\Console\Commands;

use App\Account\AccountEraser;
use App\Models\User;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Console\Command;

/**
 * Test runs and click-throughs leave the demo accounts cluttered (eight
 * workouts in a week, a 125 kg bench). This puts them back to two clean,
 * believable months.
 */
class ResetDemo extends Command
{
    protected $signature = 'demo:reset {--force : Run even in production}';

    protected $description = 'Wipe the demo accounts and seed them fresh';

    public function handle(AccountEraser $eraser): int
    {
        if (app()->isProduction() && ! $this->option('force')) {
            $this->error('This deletes accounts. Pass --force to run it in production.');

            return self::FAILURE;
        }

        User::whereIn('phone', DatabaseSeeder::DEMO_PHONES)->get()->each(fn (User $u) => $eraser->erase($u));
        $this->call('db:seed', ['--class' => DatabaseSeeder::class, '--force' => true]);

        return self::SUCCESS;
    }
}
