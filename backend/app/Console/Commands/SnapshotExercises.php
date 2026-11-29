<?php

namespace App\Console\Commands;

use App\Models\Exercise;
use Database\Seeders\ExerciseSeeder;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;

/**
 * Saves the imported wger library to database/data, so a fresh install
 * loads it in seconds instead of paging through wger's API for minutes.
 * Run after exercises:import-wger to refresh the snapshot.
 */
#[Signature('exercises:snapshot')]
#[Description('Save the exercise library to database/data for fast installs')]
class SnapshotExercises extends Command
{
    public function handle(): int
    {
        $rows = Exercise::query()->whereNotNull('wger_uuid')->orderBy('id')->get()
            ->map(fn (Exercise $e) => collect($e->getAttributes())->except(['id', 'created_at', 'updated_at'])->all())
            ->all();

        file_put_contents(ExerciseSeeder::SNAPSHOT, gzencode(json_encode($rows, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES), 9));
        $this->info('Saved '.count($rows).' exercises to '.basename(ExerciseSeeder::SNAPSHOT).'.');

        return self::SUCCESS;
    }
}
