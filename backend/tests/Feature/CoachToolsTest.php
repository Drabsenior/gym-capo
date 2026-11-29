<?php

namespace Tests\Feature;

use App\Coach\Model\ToolUseBlock;
use App\Coach\Tools\GetExerciseProgress;
use App\Coach\Tools\ToolRegistry;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class CoachToolsTest extends TestCase
{
    use RefreshDatabase;

    public static function maxes(): array
    {
        return [
            'one rep is the max' => [100, 1, 100.0],
            'epley' => [60, 8, 76.0],
            'rounds to half a kilo' => [62.5, 7, 77.0],
            'bodyweight' => [0, 12, 0.0],
        ];
    }

    #[DataProvider('maxes')]
    public function test_estimated_one_rep_max(float $kg, int $reps, float $expected): void
    {
        $this->assertSame($expected, app(GetExerciseProgress::class)->estimatedMax($kg, $reps));
    }

    public function test_bad_calls_from_the_model_become_error_results_not_crashes(): void
    {
        $registry = app(ToolRegistry::class);
        $user = User::factory()->create();

        $unknown = $registry->run($user, new ToolUseBlock('t1', 'delete_everything', []));
        $this->assertTrue($unknown->isError);

        $invalid = $registry->run($user, new ToolUseBlock('t2', 'get_exercise_progress', []));
        $this->assertTrue($invalid->isError);
        $this->assertStringContainsString('exercise', $invalid->content['error']);

        $outOfRange = $registry->run($user, new ToolUseBlock('t3', 'get_recent_workouts', ['days' => 1000]));
        $this->assertTrue($outOfRange->isError);
    }

    public function test_no_tool_can_reach_body_photos(): void
    {
        // Principle 3: body photos are never sent to an AI.
        foreach (app(ToolRegistry::class)->definitions() as $tool) {
            $this->assertStringNotContainsStringIgnoringCase('photo', $tool->name.' '.$tool->description);
        }
    }

    public function test_tool_definitions_are_stable_and_complete(): void
    {
        $names = array_map(fn ($d) => $d->name, app(ToolRegistry::class)->definitions());

        $this->assertSame([
            'get_profile', 'get_recent_workouts', 'get_exercise_progress', 'get_weight_trend',
            'get_steps_summary', 'get_milestones', 'get_todays_plan', 'get_food_log', 'get_weekly_review',
        ], $names);
    }
}
