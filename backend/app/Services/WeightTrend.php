<?php

namespace App\Services;

use App\Models\WeighIn;
use Carbon\CarbonImmutable;
use Illuminate\Support\Collection;

/**
 * Turns noisy daily weigh-ins into a trend the user can trust.
 *
 * Body weight swings 1–2 kg a day with water and food, so one scale reading
 * says little. The trend line is the average of the last week's weigh-ins,
 * and the weekly rate is a straight line fitted through the last four weeks.
 */
class WeightTrend
{
    /** Days of weigh-ins averaged into each trend point. */
    public const AVERAGE_DAYS = 7;

    /** Days the weekly rate is fitted over. */
    public const RATE_DAYS = 28;

    /** Losing more than this share of body weight a week is too fast. */
    public const MAX_SAFE_WEEKLY_LOSS = 0.01;

    /** Below this many kg a week, the weight is treated as flat. */
    public const STALL_KG_PER_WEEK = 0.1;

    /** Closer than this to the target counts as reached. */
    public const REACHED_WITHIN_KG = 0.3;

    /**
     * @param  Collection<int, WeighIn>  $entries  oldest first
     * @return list<array{date: string, weight_kg: float, trend_kg: float}>
     */
    public function points(Collection $entries): array
    {
        $points = [];
        foreach ($entries->values() as $i => $entry) {
            $since = $entry->date->subDays(self::AVERAGE_DAYS - 1);
            $window = $entries->slice(0, $i + 1)->filter(fn (WeighIn $e) => $e->date->gte($since));

            $points[] = [
                'date' => $entry->date->toDateString(),
                'weight_kg' => $entry->weight_kg,
                'trend_kg' => round($window->avg('weight_kg'), 1),
            ];
        }

        return $points;
    }

    /**
     * @param  list<array{date: string, weight_kg: float, trend_kg: float}>  $points  oldest first
     * @return array<string, mixed>
     */
    public function summary(array $points, float $startKg, ?float $targetKg, CarbonImmutable $today): array
    {
        $last = end($points) ?: null;
        $trendKg = $last['trend_kg'] ?? null;
        $rate = $this->weeklyRate($points, $today);

        $toGo = ($targetKg !== null && $trendKg !== null) ? round($targetKg - $trendKg, 1) : null;

        return [
            'start_kg' => $startKg,
            'target_kg' => $targetKg,
            'latest_kg' => $last['weight_kg'] ?? null,
            'trend_kg' => $trendKg,
            'change_kg' => $trendKg === null ? null : round($trendKg - $startKg, 1),
            'to_go_kg' => $toGo,
            'weekly_rate_kg' => $rate,
            'projected_date' => $this->projectedDate($toGo, $rate, $today),
            'pace' => $this->pace($trendKg, $toGo, $rate),
        ];
    }

    /**
     * Least-squares slope through the last RATE_DAYS of weigh-ins, in kg per
     * week. Null until there are at least 3 weigh-ins spread over a week:
     * two readings a day apart would make wild predictions.
     *
     * @param  list<array{date: string, weight_kg: float, trend_kg: float}>  $points
     */
    public function weeklyRate(array $points, CarbonImmutable $today): ?float
    {
        $since = $today->subDays(self::RATE_DAYS);
        $xy = [];
        foreach ($points as $p) {
            $date = CarbonImmutable::parse($p['date']);
            if ($date->gte($since)) {
                $xy[] = [$since->diffInDays($date), $p['weight_kg']];
            }
        }

        if (count($xy) < 3 || (end($xy)[0] - $xy[0][0]) < 7) {
            return null;
        }

        $n = count($xy);
        $meanX = array_sum(array_column($xy, 0)) / $n;
        $meanY = array_sum(array_column($xy, 1)) / $n;
        $num = $den = 0.0;
        foreach ($xy as [$x, $y]) {
            $num += ($x - $meanX) * ($y - $meanY);
            $den += ($x - $meanX) ** 2;
        }

        return round($num / $den * 7, 2);
    }

    /** When the target is reached at the current rate; null if never, or over two years away. */
    private function projectedDate(?float $toGo, ?float $rate, CarbonImmutable $today): ?string
    {
        if ($toGo === null || $rate === null || abs($toGo) <= self::REACHED_WITHIN_KG) {
            return null;
        }
        if (abs($rate) < self::STALL_KG_PER_WEEK || ($toGo > 0) !== ($rate > 0)) {
            return null; // flat, or heading the wrong way
        }

        $days = (int) ceil($toGo / ($rate / 7));

        return $days > 730 ? null : $today->addDays($days)->toDateString();
    }

    /**
     * One word the app turns into a message:
     * reached, too_fast, on_track, stalled, off_track, or null (not enough data).
     */
    private function pace(?float $trendKg, ?float $toGo, ?float $rate): ?string
    {
        if ($toGo !== null && abs($toGo) <= self::REACHED_WITHIN_KG) {
            return 'reached';
        }
        if ($rate === null || $trendKg === null) {
            return null;
        }
        // Safety in code (Principle 4): fast loss is flagged even if the
        // user asked for it.
        if ($rate < 0 && -$rate > $trendKg * self::MAX_SAFE_WEEKLY_LOSS) {
            return 'too_fast';
        }
        if (abs($rate) < self::STALL_KG_PER_WEEK) {
            return 'stalled';
        }
        if ($toGo === null) {
            return null;
        }

        return ($toGo > 0) === ($rate > 0) ? 'on_track' : 'off_track';
    }
}
