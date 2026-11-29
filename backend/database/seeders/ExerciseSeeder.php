<?php

namespace Database\Seeders;

use App\Models\Exercise;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;

/**
 * The exercise library from a snapshot of wger.de's open data (CC BY-SA 4.0,
 * https://wger.de; each row keeps its license and author). Only runs on an
 * empty library; `exercises:import-wger` refreshes it from the source.
 */
class ExerciseSeeder extends Seeder
{
    public const SNAPSHOT = __DIR__.'/../data/exercises.json.gz';

    public function run(): void
    {
        if (Exercise::query()->exists()) {
            return;
        }
        $rows = json_decode(gzdecode(file_get_contents(self::SNAPSHOT)), true);
        $now = now();

        foreach (array_chunk($rows, 200) as $chunk) {
            DB::table('exercises')->insert(array_map(fn ($r) => [...$r, 'created_at' => $now, 'updated_at' => $now], $chunk));
        }
        $this->command?->info('Exercise library: '.count($rows).' exercises (from the wger snapshot).');
    }
}
