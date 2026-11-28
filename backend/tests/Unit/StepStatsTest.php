<?php

namespace Tests\Unit;

use App\Services\StepStats;
use Carbon\CarbonImmutable;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;

class StepStatsTest extends TestCase
{
    /** Each row: steps by days ago (0 = today) → streak with an 8,000 goal. */
    public static function streaks(): array
    {
        return [
            'three days including today' => [[0 => 9000, 1 => 8000, 2 => 12000, 3 => 100], 3],
            'today not done yet still counts yesterday back' => [[0 => 2000, 1 => 9000, 2 => 9000], 2],
            'a gap breaks it' => [[0 => 9000, 1 => 9000, 3 => 9000], 2],
            'a missed yesterday is zero' => [[0 => 500, 1 => 500, 2 => 9000], 0],
            'no data' => [[], 0],
        ];
    }

    #[DataProvider('streaks')]
    public function test_streak(array $byDaysAgo, int $expected): void
    {
        $today = CarbonImmutable::parse('2026-11-28');
        $byDate = collect($byDaysAgo)->mapWithKeys(fn ($steps, $ago) => [$today->subDays($ago)->toDateString() => $steps]);

        $this->assertSame($expected, (new StepStats)->streak($byDate, 8000, $today));
    }
}
