<?php

namespace App\Coach\Tools;

use App\Coach\Model\ToolDefinition;
use App\Coach\Model\ToolResultBlock;
use App\Coach\Model\ToolUseBlock;
use App\Models\User;
use Illuminate\Support\Facades\Validator;
use Throwable;

/** Every tool the coach has, and the one safe way to run them. */
class ToolRegistry
{
    /** @var array<string, CoachTool> */
    private array $tools = [];

    public function __construct(
        GetProfile $profile,
        GetRecentWorkouts $workouts,
        GetExerciseProgress $exercise,
        GetWeightTrend $weight,
        GetStepsSummary $steps,
        GetMilestones $milestones,
        GetTodaysPlan $plan,
        GetFoodLog $food,
        GetWeeklyReview $week,
    ) {
        foreach (func_get_args() as $tool) {
            $this->tools[$tool->name()] = $tool;
        }
    }

    /** @return list<ToolDefinition> in a fixed order (stable prompts cache better) */
    public function definitions(): array
    {
        return array_values(array_map(
            fn (CoachTool $t) => new ToolDefinition($t->name(), $t->description(), $t->inputSchema()),
            $this->tools,
        ));
    }

    public function label(User $user, string $name, array $input): string
    {
        return isset($this->tools[$name]) ? $this->tools[$name]->label($user, $input) : 'Thinking';
    }

    /**
     * Runs a call from the model. A model can ask for anything, so unknown
     * tools and bad input come back as an error result for the model to
     * read, never as an exception that ends the chat.
     */
    public function run(User $user, ToolUseBlock $call): ToolResultBlock
    {
        $tool = $this->tools[$call->name] ?? null;
        if ($tool === null) {
            return new ToolResultBlock($call->id, ['error' => "No tool called {$call->name}."], true);
        }

        $validator = Validator::make($call->input, $tool->rules());
        if ($validator->fails()) {
            return new ToolResultBlock($call->id, ['error' => $validator->errors()->first()], true);
        }

        try {
            return new ToolResultBlock($call->id, $tool->run($user, $validator->validated()));
        } catch (Throwable $e) {
            report($e);

            return new ToolResultBlock($call->id, ['error' => 'That lookup failed. Try answering without it.'], true);
        }
    }

    /** Input checks only, for evals. */
    public function inputIsValid(ToolUseBlock $call): bool
    {
        $tool = $this->tools[$call->name] ?? null;

        return $tool !== null && Validator::make($call->input, $tool->rules())->passes();
    }
}
