<?php

namespace Tests\Unit;

use App\Models\WeighIn;
use App\Services\WeightTrend;
use Carbon\CarbonImmutable;
use Tests\TestCase;

class WeightTrendTest extends TestCase
{
    private WeightTrend $trend;

    private CarbonImmutable $today;

    protected function setUp(): void
    {
        parent::setUp();
        $this->trend = new WeightTrend;
        $this->today = CarbonImmutable::parse('2026-11-28');
    }

    /** @param  array<int, float>  $byDaysAgo  days ago → kg */
    private function entries(array $byDaysAgo)
    {
        krsort($byDaysAgo);

        return collect($byDaysAgo)->map(fn ($kg, $ago) => new WeighIn([
            'date' => $this->today->subDays($ago)->toDateString(),
            'weight_kg' => $kg,
        ]))->values();
    }

    public function test_the_trend_averages_the_last_week_of_weigh_ins(): void
    {
        $points = $this->trend->points($this->entries([9 => 90, 6 => 82, 3 => 81, 0 => 80]));

        $this->assertSame(90.0, $points[0]['trend_kg']);
        // 9 days ago is outside the last point's week: (82 + 81 + 80) / 3
        $this->assertSame(81.0, $points[3]['trend_kg']);
        $this->assertSame(80.0, $points[3]['weight_kg']);
    }

    public function test_a_steady_loss_projects_a_finish_date(): void
    {
        // 0.5 kg a week for four weeks: 82 → 80.
        $points = $this->trend->points($this->entries([28 => 82, 21 => 81.5, 14 => 81, 7 => 80.5, 0 => 80]));
        $summary = $this->trend->summary($points, 83, 78, $this->today);

        $this->assertSame(-0.5, $summary['weekly_rate_kg']);
        $this->assertSame('on_track', $summary['pace']);
        // Only today's weigh-in is inside the last week, so the trend is 80:
        // 2 kg to go at 0.5 kg a week is 28 days.
        $this->assertSame(-2.0, $summary['to_go_kg']);
        $this->assertSame('2026-12-26', $summary['projected_date']);
        $this->assertSame(-3.0, $summary['change_kg']);
    }

    public function test_losing_over_one_percent_a_week_is_flagged(): void
    {
        $points = $this->trend->points($this->entries([14 => 84, 7 => 82, 0 => 80]));

        $this->assertSame('too_fast', $this->trend->summary($points, 84, 70, $this->today)['pace']);
    }

    public function test_heading_away_from_the_target_is_off_track(): void
    {
        $points = $this->trend->points($this->entries([14 => 80, 7 => 80.5, 0 => 81]));
        $summary = $this->trend->summary($points, 80, 75, $this->today);

        $this->assertSame('off_track', $summary['pace']);
        $this->assertNull($summary['projected_date']);
    }

    public function test_a_flat_weight_is_stalled(): void
    {
        $points = $this->trend->points($this->entries([14 => 80, 7 => 80.1, 0 => 80]));

        $this->assertSame('stalled', $this->trend->summary($points, 80, 75, $this->today)['pace']);
    }

    public function test_too_little_data_gives_no_rate_and_no_guess(): void
    {
        $points = $this->trend->points($this->entries([2 => 80, 0 => 79]));
        $summary = $this->trend->summary($points, 80, 75, $this->today);

        $this->assertNull($summary['weekly_rate_kg']);
        $this->assertNull($summary['projected_date']);
        $this->assertNull($summary['pace']);
    }

    public function test_close_to_the_target_counts_as_reached(): void
    {
        $points = $this->trend->points($this->entries([0 => 75.2]));

        $this->assertSame('reached', $this->trend->summary($points, 80, 75, $this->today)['pace']);
    }

    public function test_no_weigh_ins_at_all(): void
    {
        $summary = $this->trend->summary([], 80, null, $this->today);

        $this->assertNull($summary['trend_kg']);
        $this->assertNull($summary['change_kg']);
        $this->assertNull($summary['pace']);
    }
}
