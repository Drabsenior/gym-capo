<?php

namespace Database\Seeders;

use App\Models\Food;
use Illuminate\Database\Seeder;

/** The built-in food list. Safe to run again: matched by name. */
class FoodSeeder extends Seeder
{
    public function run(): void
    {
        $rows = array_map(fn (array $f) => [
            'name' => $f[0], 'emoji' => $f[1], 'category' => $f[2], 'serving' => $f[3],
            'kcal' => $f[4], 'protein_g' => $f[5], 'carbs_g' => $f[6], 'fat_g' => $f[7],
        ], require database_path('data/foods.php'));

        Food::upsert($rows, ['name'], ['emoji', 'category', 'serving', 'kcal', 'protein_g', 'carbs_g', 'fat_g']);
    }
}
