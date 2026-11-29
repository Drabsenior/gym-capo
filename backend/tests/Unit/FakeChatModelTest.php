<?php

namespace Tests\Unit;

use App\Coach\Providers\FakeChatModel;
use App\Coach\Providers\FakeReplies;
use App\Review\TemplateWriter;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;

class FakeChatModelTest extends TestCase
{
    public static function questions(): array
    {
        return [
            ["How's my bench progressing?", [['get_exercise_progress', ['exercise' => 'bench press']]]],
            ['How much weight should I squat?', [['get_exercise_progress', ['exercise' => 'squats']]]],
            ['Am I losing weight?', [['get_weight_trend', []]]],
            ['steps today?', [['get_steps_summary', []]]],
            ['What should I do today?', [['get_todays_plan', []]]],
            ['How are my goals and my recent workouts?', [['get_milestones', []], ['get_recent_workouts', ['days' => 14]]]],
            ['hello there', []],
        ];
    }

    #[DataProvider('questions')]
    public function test_it_picks_tools_like_a_model_would(string $question, array $expected): void
    {
        $this->assertSame($expected, (new FakeChatModel(new FakeReplies(new TemplateWriter)))->pickTools($question));
    }
}
