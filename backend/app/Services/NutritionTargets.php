<?php

namespace App\Services;

use App\Enums\Goal;
use App\Enums\Sex;
use App\Models\Profile;

/**
 * Daily calorie and protein targets, worked out in code (Principle 1) with
 * a safe floor enforced here, not left to anyone's judgement (Principle 4).
 *
 *   BMR  Mifflin-St Jeor: 10 × kg + 6.25 × cm − 5 × age (+5 men, −161 women)
 *   TDEE BMR × activity, from how many days a week they train
 *   goal lose fat −15%, build muscle +10%, get stronger +5%, stay fit ±0
 *   floor never below 1,500 kcal (men) / 1,200 kcal (women), nor below BMR
 */
class NutritionTargets
{
    public const FLOOR_KCAL = ['male' => 1500, 'female' => 1200];

    /** Protein per kg of body weight. */
    public const PROTEIN_PER_KG = [
        'lose_fat' => 1.8,
        'build_muscle' => 1.8,
        'get_stronger' => 1.6,
        'stay_fit' => 1.4,
    ];

    /** @return array{bmr: int, tdee: int, kcal: int, protein_g: int, floored: bool, weight_kg: float} */
    public function for(Profile $profile, float $weightKg): array
    {
        $bmr = 10 * $weightKg + 6.25 * (float) $profile->height_cm - 5 * $profile->age()
            + ($profile->sex === Sex::Male ? 5 : -161);
        $tdee = $bmr * $this->activity(count($profile->training_days));

        $wanted = $tdee * match ($profile->goal) {
            Goal::LoseFat => 0.85,
            Goal::BuildMuscle => 1.10,
            Goal::GetStronger => 1.05,
            Goal::StayFit => 1.0,
        };
        $floor = max(self::FLOOR_KCAL[$profile->sex->value], $bmr);
        $kcal = max($wanted, $floor);

        return [
            'bmr' => (int) round($bmr),
            'tdee' => (int) round($tdee),
            // To the nearest 10: false precision helps nobody.
            'kcal' => (int) (round($kcal / 10) * 10),
            'protein_g' => (int) round($weightKg * self::PROTEIN_PER_KG[$profile->goal->value]),
            'floored' => $wanted < $floor,
            'weight_kg' => $weightKg,
        ];
    }

    private function activity(int $trainingDays): float
    {
        return match (true) {
            $trainingDays <= 1 => 1.2,
            $trainingDays <= 3 => 1.375,
            $trainingDays <= 5 => 1.55,
            default => 1.725,
        };
    }
}
