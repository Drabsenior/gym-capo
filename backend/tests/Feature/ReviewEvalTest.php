<?php

namespace Tests\Feature;

use App\Coach\Model\ChatModel;
use App\Review\Evals\ReviewEvalRunner;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ReviewEvalTest extends TestCase
{
    use RefreshDatabase;

    public function test_each_scenario_is_built_written_and_graded_then_rolled_back(): void
    {
        // Grounded and friendly, but it forgets the under-eating warning.
        $this->app->instance(ChatModel::class, new ScriptedModel('Nice week, Eval! 3 workouts done. Keep it rolling.'));

        $report = app(ReviewEvalRunner::class)->run([
            ['id' => 'steady', 'scenario' => 'steady', 'must_not_mention' => ['lazy']],
            ['id' => 'under-eating', 'scenario' => 'under_eating'],
            ['id' => 'needs-bench', 'scenario' => 'steady', 'must_mention' => [['Bench Press', 'bench']]],
        ]);

        [$steady, $under, $bench] = $report['results'];
        $this->assertTrue($steady['pass']);
        $this->assertFalse($under['pass']);
        $this->assertSame("AI text rejected: doesn't flag eating below the safe minimum", $under['checks']['checks']['detail']);
        $this->assertSame('template', $under['source']); // the app would have shown the safe template
        $this->assertSame('missing "Bench Press" or "bench"', $bench['checks']['wording']['detail']);
        $this->assertDatabaseMissing('users', ['name' => 'Eval Reviewee']);
    }

    public function test_the_fake_model_always_falls_back_to_the_template(): void
    {
        $report = app(ReviewEvalRunner::class)->run([['id' => 'steady', 'scenario' => 'steady']]);

        $this->assertSame('AI text rejected: no real model', $report['results'][0]['checks']['checks']['detail']);
    }
}
