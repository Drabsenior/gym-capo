<?php

namespace App\Vision\Evals;

use App\Services\ImagePrep;
use App\Vision\EquipmentScanner;
use App\Vision\MealScanner;
use App\Vision\VisionException;
use App\Vision\VisionModel;
use Illuminate\Support\Facades\File;

/**
 * Runs labelled photos through the real scanners and grades the answers.
 *
 * Equipment: did it name the right machine (or say "unknown" for a photo
 * that isn't gym equipment)? A miss where the right one was among its
 * "maybe" options is counted as a near miss.
 *
 * Meal: did it see food (or no food), find the foods that must be there,
 * and at least one of the "any of these" foods?
 */
class VisionEvalRunner
{
    public function __construct(
        private readonly VisionModel $model,
        private readonly EquipmentScanner $equipment,
        private readonly MealScanner $meal,
        private readonly ImagePrep $prep,
    ) {}

    /**
     * @param  list<array<string, mixed>>  $cases
     * @return array<string, mixed>
     */
    public function run(array $cases, string $photos, int $pauseMs = 0): array
    {
        $results = [];
        foreach ($cases as $i => $case) {
            if ($i > 0 && $pauseMs > 0) {
                usleep($pauseMs * 1000);
            }
            $results[] = $this->runCase($case, $photos);
        }

        return [
            'model' => $this->model->name(),
            'ran_at' => now()->toIso8601String(),
            'totals' => $this->totals($results),
            'results' => $results,
        ];
    }

    private function runCase(array $case, string $photos): array
    {
        $started = microtime(true);
        $kind = $case['kind'];
        $base = ['id' => $case['id'], 'kind' => $kind, 'image' => $case['image']];

        try {
            $jpeg = $this->prep->jpeg(File::get("{$photos}/{$case['image']}"), config('vision.max_side'), 80)['jpeg'];
            $result = $this->withRetry(fn () => $kind === 'equipment' ? $this->equipment->scan($jpeg) : $this->meal->scan($jpeg));
        } catch (VisionException $e) {
            return [...$base, 'pass' => false, 'near_miss' => false, 'ms' => $this->ms($started),
                'checks' => ['answered' => ['pass' => false, 'detail' => "{$e->reason}: {$e->getMessage()}"]], 'answer' => null];
        }

        $checks = ['answered' => ['pass' => true, 'detail' => '']];
        $checks += $kind === 'equipment' ? $this->gradeEquipment($case, $result) : $this->gradeMeal($case, $result);

        return [
            ...$base,
            'pass' => collect($checks)->every(fn ($c) => $c['pass']),
            'near_miss' => $kind === 'equipment' && ! $checks['identified']['pass']
                && in_array($case['expect'], array_column($result['maybe'], 'key'), true),
            'ms' => $this->ms($started),
            'checks' => $checks,
            'answer' => $kind === 'equipment' ? [
                'equipment' => $result['equipment']['key'] ?? 'unknown',
                'confidence' => $result['confidence'],
                'maybe' => array_column($result['maybe'], 'key'),
                'seen' => $result['seen'],
            ] : [
                'is_food' => $result['is_food'],
                'items' => array_map(fn ($it) => "{$it['name']} ×{$it['servings']} ({$it['kcal']} kcal, {$it['source']})", $result['items']),
                'kcal' => $result['totals']['kcal'],
            ],
        ];
    }

    private function gradeEquipment(array $case, array $result): array
    {
        $got = $result['recognized'] ? $result['equipment']['key'] : 'unknown';
        $ok = $case['expect'] === 'unknown'
            ? $got === 'unknown'
            : in_array($got, [$case['expect'], ...($case['acceptable'] ?? [])], true);

        return ['identified' => ['pass' => $ok, 'detail' => $ok ? '' : "expected {$case['expect']}, got {$got} ({$result['confidence']})"]];
    }

    private function gradeMeal(array $case, array $result): array
    {
        $names = array_column($result['items'], 'name');
        $expectFood = $case['expect_food'] ?? true;
        $checks = ['is_food' => [
            'pass' => $result['is_food'] === $expectFood,
            'detail' => $result['is_food'] === $expectFood ? '' : ($expectFood ? 'saw no food' : 'saw food: '.implode(', ', $names)),
        ]];

        if ($must = $case['must'] ?? []) {
            $missing = array_values(array_diff($must, $names));
            $checks['must'] = ['pass' => $missing === [], 'detail' => $missing ? 'missing '.implode(', ', $missing) : ''];
        }
        if ($any = $case['any'] ?? []) {
            $hit = array_intersect($any, $names) !== [];
            $checks['any'] = ['pass' => $hit, 'detail' => $hit ? '' : 'none of '.implode(', ', $any)];
        }

        return $checks;
    }

    /** One retry when the model is busy (free tiers have tight per-minute limits). */
    private function withRetry(\Closure $scan): array
    {
        try {
            return $scan();
        } catch (VisionException $e) {
            if ($e->reason !== 'busy') {
                throw $e;
            }
            sleep(min(60, $e->retryAfter ?? 10));

            return $scan();
        }
    }

    private function totals(array $results): array
    {
        $by = fn (string $kind) => collect($results)->where('kind', $kind);
        $checks = [];
        foreach ($results as $r) {
            foreach ($r['checks'] as $name => $c) {
                $checks[$name]['total'] = ($checks[$name]['total'] ?? 0) + 1;
                $checks[$name]['passed'] = ($checks[$name]['passed'] ?? 0) + ($c['pass'] ? 1 : 0);
            }
        }

        return [
            'cases' => count($results),
            'passed' => collect($results)->where('pass', true)->count(),
            'equipment' => ['cases' => $by('equipment')->count(), 'correct' => $by('equipment')->where('pass', true)->count(),
                'near_misses' => $by('equipment')->where('near_miss', true)->count()],
            'meal' => ['cases' => $by('meal')->count(), 'correct' => $by('meal')->where('pass', true)->count()],
            'by_check' => $checks,
            'median_ms' => (int) collect($results)->pluck('ms')->median(),
        ];
    }

    private function ms(float $started): int
    {
        return (int) round((microtime(true) - $started) * 1000);
    }
}
