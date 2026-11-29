<?php

namespace App\Services;

/**
 * Epley's formula: weight × (1 + reps / 30), to the nearest 0.5 kg. A
 * single rep is the max itself.
 */
final class OneRepMax
{
    public static function estimate(float $weight, int $reps): float
    {
        if ($weight <= 0) {
            return 0.0;
        }
        $max = $reps <= 1 ? $weight : $weight * (1 + $reps / 30);

        return round($max * 2) / 2;
    }
}
