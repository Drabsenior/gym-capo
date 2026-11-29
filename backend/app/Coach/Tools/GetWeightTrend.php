<?php

namespace App\Coach\Tools;

use App\Models\User;
use App\Services\WeightTrend;

class GetWeightTrend implements CoachTool
{
    use NoInput;

    public function __construct(private WeightTrend $trend) {}

    public function name(): string
    {
        return 'get_weight_trend';
    }

    public function description(): string
    {
        return 'Body weight: the 7-day trend, change since start, kg to the target, the weekly rate over 4 weeks, the projected date, the pace verdict (reached, too_fast, on_track, stalled, off_track) and the last few weigh-ins.';
    }

    public function label(User $user, array $input): string
    {
        return 'Checking your weight trend';
    }

    public function run(User $user, array $input): array
    {
        $today = $user->localToday();
        $entries = $user->weighIns()
            ->where('date', '>=', $today->subDays(WeightTrend::RATE_DAYS + WeightTrend::AVERAGE_DAYS)->toDateString())
            ->orderBy('date')
            ->get();
        $points = $this->trend->points($entries);
        $profile = $user->profile;

        $s = $this->trend->summary(
            $points,
            (float) $profile?->start_weight_kg,
            $profile?->target_weight_kg === null ? null : (float) $profile->target_weight_kg,
            $today,
        );

        return [
            // Amounts with a direction instead of signed numbers: a model
            // reading "to_go_kg: -4.3" out loud says "-4.3 kg left".
            'summary' => [
                'start_kg' => $s['start_kg'],
                'target_kg' => $s['target_kg'],
                'latest_kg' => $s['latest_kg'],
                'seven_day_average_kg' => $s['trend_kg'],
                'since_start' => self::amount($s['change_kg'], 'down', 'up'),
                'to_goal' => $s['pace'] === 'reached' ? 'reached' : self::amount($s['to_go_kg'], 'to lose', 'to gain'),
                'weekly_rate' => self::amount($s['weekly_rate_kg'], 'losing', 'gaining'),
                'projected_date' => $s['projected_date'],
                'pace' => $s['pace'],
            ],
            'recent_weigh_ins' => array_map(
                fn ($p) => ['date' => $p['date'], 'weight_kg' => $p['weight_kg']],
                array_slice($points, -5),
            ),
        ];
    }

    /** @return array{kg: float, direction: string}|null */
    private static function amount(?float $value, string $less, string $more): ?array
    {
        return $value === null ? null : [
            'kg' => abs($value),
            'direction' => $value < 0 ? $less : ($value > 0 ? $more : 'no change'),
        ];
    }
}
