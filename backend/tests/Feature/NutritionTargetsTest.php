<?php

namespace Tests\Feature;

use App\Enums\Goal;
use App\Enums\Sex;
use App\Models\Profile;
use App\Services\NutritionTargets;
use Tests\TestCase;

class NutritionTargetsTest extends TestCase
{
    private function profile(Sex $sex, float $heightCm, string $born, Goal $goal, array $days): Profile
    {
        return new Profile([
            'sex' => $sex, 'height_cm' => $heightCm, 'birth_date' => $born,
            'goal' => $goal, 'training_days' => $days, 'start_weight_kg' => 0,
        ]);
    }

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo('2026-11-28');
    }

    public function test_a_cut_is_15_percent_under_maintenance(): void
    {
        // BMR 10×80 + 6.25×180 − 5×30 + 5 = 1,780; × 1.375 (3 days) = 2,447.5; × 0.85 = 2,080.
        $t = (new NutritionTargets)->for($this->profile(Sex::Male, 180, '1996-01-01', Goal::LoseFat, [1, 3, 5]), 80);

        $this->assertSame(['bmr' => 1780, 'tdee' => 2448, 'kcal' => 2080, 'protein_g' => 144, 'floored' => false, 'weight_kg' => 80.0], $t);
    }

    public function test_building_muscle_eats_above_maintenance(): void
    {
        $t = (new NutritionTargets)->for($this->profile(Sex::Male, 180, '1996-01-01', Goal::BuildMuscle, [1, 2, 3, 4, 5]), 80);

        // 1,780 × 1.55 = 2,759 × 1.10 = 3,034.9 → 3,030.
        $this->assertSame(3030, $t['kcal']);
    }

    public function test_the_target_never_drops_below_the_safe_floor(): void
    {
        // BMR 500 + 1,000 − 200 − 161 = 1,139; × 1.2 × 0.85 = 1,162 → floored to 1,200.
        $t = (new NutritionTargets)->for($this->profile(Sex::Female, 160, '1986-01-01', Goal::LoseFat, [6]), 50);

        $this->assertSame(1200, $t['kcal']);
        $this->assertTrue($t['floored']);
    }
}
