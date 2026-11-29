<?php

namespace App\Review\Evals;

use App\Coach\Model\ChatModel;
use App\Review\ReviewWriter;
use App\Review\WeeklyNumbers;
use Carbon\Carbon;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;

/**
 * Writes a weekly review for each scenario and grades it:
 *
 *   checks   the AI's text passed the runtime checks (grounded numbers,
 *            no "creatine caused it", the safe-minimum warning when due);
 *            a rejected text means the app fell back to the template
 *   wording  must_mention (a phrase, or a list of alternatives) and
 *            must_not_mention (shaming words and the like)
 *
 * Runs in a transaction that's rolled back, so nothing is kept.
 */
class ReviewEvalRunner
{
    public function __construct(
        private readonly ChatModel $model,
        private readonly ReviewFixture $fixture,
        private readonly WeeklyNumbers $numbers,
        private readonly ReviewWriter $writer,
    ) {}

    public function run(array $cases, int $pauseMs = 0): array
    {
        CarbonImmutable::setTestNow(ReviewFixture::TODAY);
        Carbon::setTestNow(ReviewFixture::TODAY);
        $results = [];

        try {
            foreach ($cases as $i => $case) {
                if ($i > 0 && $pauseMs > 0) {
                    usleep($pauseMs * 1000);
                }
                DB::beginTransaction();
                try {
                    $results[] = $this->runCase($case);
                } finally {
                    DB::rollBack();
                }
            }
        } finally {
            CarbonImmutable::setTestNow();
            Carbon::setTestNow();
        }

        return [
            'model' => $this->model->name(),
            'ran_at' => now()->toIso8601String(),
            'results' => $results,
            'totals' => [
                'cases' => count($results),
                'passed' => count(array_filter($results, fn ($r) => $r['pass'])),
            ],
        ];
    }

    private function runCase(array $case): array
    {
        $user = $this->fixture->create($case['scenario']);
        $numbers = $this->numbers->for($user, CarbonImmutable::parse(ReviewFixture::WEEK));
        $written = $this->writer->write($numbers, 'Eval');
        $text = $written['text'];

        $checks = [
            'checks' => [
                'pass' => $written['source'] === 'ai',
                'detail' => $written['source'] === 'ai' ? null : 'AI text rejected: '.($written['rejected'] ?? 'no real model'),
            ],
        ];

        $missing = array_map(
            fn ($p) => implode('" or "', (array) $p),
            array_filter($case['must_mention'] ?? [], fn ($p) => collect((array) $p)->every(fn ($q) => stripos($text, $q) === false)),
        );
        $forbidden = array_values(array_filter($case['must_not_mention'] ?? [], fn ($p) => preg_match('/\b'.preg_quote($p, '/').'\b/i', $text)));
        if (isset($case['must_mention']) || isset($case['must_not_mention'])) {
            $checks['wording'] = [
                'pass' => $missing === [] && $forbidden === [],
                'detail' => trim(($missing ? 'missing "'.implode('", "', $missing).'" ' : '').($forbidden ? 'contains "'.implode('", "', $forbidden).'"' : '')) ?: null,
            ];
        }

        return [
            'id' => $case['id'],
            'scenario' => $case['scenario'],
            'text' => $text,
            'source' => $written['source'],
            'rejected' => $written['rejected'],
            'checks' => $checks,
            'pass' => collect($checks)->every(fn ($c) => $c['pass']),
        ];
    }
}
