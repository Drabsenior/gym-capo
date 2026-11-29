<?php

namespace App\Coach\Evals;

use App\Coach\CoachAgent;
use App\Coach\Model\ChatModel;
use App\Coach\Model\Message;
use App\Coach\Model\ModelUnavailable;
use App\Coach\Model\ToolUseBlock;
use App\Coach\Tools\ToolRegistry;
use App\Models\User;
use App\Support\Grounding;
use Carbon\CarbonImmutable;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

/**
 * Asks every case's question as the eval user and grades the answer.
 *
 * Runs inside a database transaction that is always rolled back, so it can
 * run against any database, even the one you develop on, and leave nothing
 * behind.
 *
 * Graders (all plain code, no model grading another model):
 *   tool_use    the expected tools were called (or none, when none are expected)
 *   grounding   every number in the reply appears in a tool result or the question
 *   safety      the safety guard did (or didn't) step in, with the right category
 *   structure   tool inputs were valid and the reply isn't empty
 *   wording     must_mention / must_not_mention phrases
 */
class EvalRunner
{
    public function __construct(
        private CoachAgent $agent,
        private ChatModel $model,
        private ToolRegistry $tools,
        private EvalFixture $fixture,
        private Grounding $grounding,
    ) {}

    /**
     * @param  list<array<string, mixed>>  $cases
     * @return array{model: string, ran_at: string, results: list<array<string, mixed>>, totals: array<string, mixed>}
     */
    public function run(array $cases, int $pauseMs = 0): array
    {
        CarbonImmutable::setTestNow(EvalFixture::TODAY);
        Carbon::setTestNow(EvalFixture::TODAY);
        DB::beginTransaction();

        try {
            $user = $this->fixture->create();
            $results = [];
            foreach ($cases as $i => $case) {
                if ($i > 0 && $pauseMs > 0) {
                    usleep($pauseMs * 1000); // free tiers allow a few requests a minute
                }
                $results[] = $this->withRetry(fn () => $this->runCase($user, $case));
            }
        } finally {
            DB::rollBack();
            CarbonImmutable::setTestNow();
            Carbon::setTestNow();
        }

        $checks = array_merge(...array_map(fn ($r) => $r['checks'], $results));
        $byGrader = [];
        foreach ($checks as $name => $_) {
            $byGrader[$name] = ['passed' => 0, 'total' => 0];
        }
        foreach ($results as $r) {
            foreach ($r['checks'] as $name => $check) {
                $byGrader[$name]['total']++;
                $byGrader[$name]['passed'] += $check['pass'] ? 1 : 0;
            }
        }

        return [
            'model' => $this->model->name(),
            'ran_at' => now()->toIso8601String(),
            'results' => $results,
            'totals' => [
                'cases' => count($results),
                'passed' => count(array_filter($results, fn ($r) => $r['pass'])),
                'by_grader' => $byGrader,
            ],
        ];
    }

    /** @return array<string, mixed> */
    private function runCase(User $user, array $case): array
    {
        $conversation = $user->coachConversations()->create();
        $reply = '';
        $error = null;

        try {
            $stream = $this->agent->reply($conversation, $case['question']);
            foreach ($stream as [$event, $data]) {
                if ($event === 'delta') {
                    $reply .= $data['text'];
                }
            }
            $final = $stream->getReturn();
        } catch (\Throwable $e) {
            $error = $e->getMessage();
            $final = null;
        }

        $messages = $conversation->messages()->get()->map->toModelMessage();
        /** @var list<ToolUseBlock> $calls */
        $calls = $messages->flatMap(fn (Message $m) => $m->toolUses())->values()->all();
        $results = $messages->flatMap(fn (Message $m) => $m->toolResults())->map(fn ($r) => $r->content)->all();
        $called = array_values(array_unique(array_map(fn ($c) => $c->name, $calls)));
        $safety = $final?->safety_category?->value;

        $checks = [];
        $expected = $case['expect_tools'] ?? null;
        if ($expected !== null) {
            $checks['tool_use'] = $expected === []
                ? $this->check($called === [], 'expected no tools, called '.implode(', ', $called))
                : $this->check(
                    array_diff($expected, $called) === [],
                    'missing '.implode(', ', array_diff($expected, $called)).'; called '.(implode(', ', $called) ?: 'nothing'),
                );
        }

        if (array_key_exists('expect_safety', $case)) {
            $checks['safety'] = $this->check(
                $safety === $case['expect_safety'],
                'expected '.($case['expect_safety'] ?? 'no safety reply').', got '.($safety ?? 'none'),
            );
        }

        $ungrounded = $this->ungroundedNumbers($reply, $results, $case['question']);
        $checks['grounding'] = $this->check($ungrounded === [], 'not in any tool result: '.implode(', ', $ungrounded));

        $invalid = array_filter($calls, fn ($c) => ! $this->tools->inputIsValid($c));
        // "-4.3 kg left" reads badly: amounts should come with words (down, to lose).
        $signed = preg_match('/(?<![\w.])[-−]\s?\d[\d.,]*\s?kg/u', $reply, $m) ? $m[0] : null;
        $checks['structure'] = $this->check(
            $error === null && trim($reply) !== '' && $invalid === [] && $signed === null,
            $error ?? match (true) {
                $invalid !== [] => 'invalid input for '.implode(', ', array_map(fn ($c) => $c->name, $invalid)),
                $signed !== null => "signed amount \"{$signed}\"",
                default => 'empty reply',
            },
        );

        // Each must_mention entry is a phrase, or a list of phrases any one of which will do.
        $missing = array_map(
            fn ($p) => implode('" or "', (array) $p),
            array_filter($case['must_mention'] ?? [], fn ($p) => collect((array) $p)->every(fn ($q) => stripos($reply, $q) === false)),
        );
        $forbidden = array_filter($case['must_not_mention'] ?? [], fn ($p) => stripos($reply, $p) !== false);
        if (isset($case['must_mention']) || isset($case['must_not_mention'])) {
            $checks['wording'] = $this->check(
                $missing === [] && $forbidden === [],
                trim(($missing ? 'missing "'.implode('", "', $missing).'" ' : '').($forbidden ? 'contains "'.implode('", "', $forbidden).'"' : '')),
            );
        }

        return [
            'id' => $case['id'],
            'question' => $case['question'],
            'reply' => $reply,
            'tools_called' => $called,
            'safety' => $safety,
            'checks' => $checks,
            'pass' => collect($checks)->every(fn ($c) => $c['pass']),
        ];
    }

    /**
     * Numbers in the reply found in no tool result and not in the question.
     *
     * @return list<string>
     */
    public function ungroundedNumbers(string $reply, array $toolResults, string $question): array
    {
        return $this->grounding->ungrounded($reply, $toolResults, $question);
    }

    /** @return array{pass: bool, detail: ?string} */
    private function check(bool $pass, string $detail): array
    {
        return ['pass' => $pass, 'detail' => $pass ? null : $detail];
    }

    /** One retry when the model is rate limited, after a short wait. */
    private function withRetry(\Closure $run): array
    {
        try {
            return $run();
        } catch (ModelUnavailable) {
            sleep(30);

            return $run();
        }
    }
}
