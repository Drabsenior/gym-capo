<?php

namespace Tests\Unit;

use App\Enums\Difficulty;
use App\Services\ProgressionAdvisor;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;

class ProgressionAdvisorTest extends TestCase
{
    /** Each row: last top weight, reps, how it felt → expected weight, reps. */
    public static function cases(): array
    {
        return [
            'easy adds two steps' => [60, 8, Difficulty::Easy, 65.0, 8],
            'moderate adds one step' => [60, 8, Difficulty::Moderate, 62.5, 8],
            'hard keeps the weight' => [60, 8, Difficulty::Hard, 60.0, 8],
            'very hard drops ~10%' => [60, 8, Difficulty::VeryHard, 55.0, 8],
            'unrated keeps the weight' => [60, 8, null, 60.0, 8],
            'light weights use 1 kg steps' => [12, 10, Difficulty::Moderate, 13.0, 10],
            'bodyweight easy adds reps' => [0, 10, Difficulty::Easy, 0.0, 13],
            'bodyweight very hard removes reps' => [0, 10, Difficulty::VeryHard, 0.0, 8],
            'very hard always goes lighter' => [2, 10, Difficulty::VeryHard, 1.0, 10],
            'but never down to zero' => [1, 10, Difficulty::VeryHard, 1.0, 10],
        ];
    }

    #[DataProvider('cases')]
    public function test_next_weight(float $weight, int $reps, ?Difficulty $felt, float $expectedWeight, int $expectedReps): void
    {
        $next = (new ProgressionAdvisor)->next($weight, $reps, $felt);

        $this->assertSame($expectedWeight, $next['weight_kg']);
        $this->assertSame($expectedReps, $next['reps']);
        $this->assertNotEmpty($next['reason']);
    }
}
