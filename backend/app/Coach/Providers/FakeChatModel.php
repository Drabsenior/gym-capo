<?php

namespace App\Coach\Providers;

use App\Coach\Model\ChatModel;
use App\Coach\Model\ChatRequest;
use App\Coach\Model\Finished;
use App\Coach\Model\StopReason;
use App\Coach\Model\TextDelta;
use App\Coach\Model\ToolCall;
use App\Coach\Model\ToolUseBlock;
use Illuminate\Support\Str;

/**
 * A scripted stand-in for a real model, so the whole coach (tools, loop,
 * streaming, storage, app, evals) works with no API key and no cost.
 *
 * It behaves like a tool-using model in two turns:
 *   1. a question comes in → it picks tools by keyword and stops with tool_use
 *   2. tool results come in → it writes an answer from them and stops with end_turn
 *
 * It only ever repeats numbers that appear in the tool results, so it passes
 * the grounding eval by construction. A real model has to earn that.
 */
class FakeChatModel implements ChatModel
{
    /** Exercise words → what to search for. */
    private const LIFTS = [
        '/\bbench/i' => 'bench press',
        '/\bsquat/i' => 'squats',
        '/\bdead ?lift/i' => 'deadlift',
        '/\b(overhead|shoulder) press|\bohp\b/i' => 'shoulder press',
        '/\bpull[- ]?ups?\b|\bchin[- ]?ups?\b/i' => 'pull-ups',
        '/\blat pull/i' => 'lat pull',
        '/\brows?\b/i' => 'row',
        '/\bcurls?\b/i' => 'curl',
        '/\bleg press/i' => 'leg press',
        '/\bdips?\b/i' => 'dips',
    ];

    public function __construct(private FakeReplies $replies, private int $delayMs = 0) {}

    public function name(): string
    {
        return 'fake';
    }

    public function stream(ChatRequest $request): iterable
    {
        $last = $request->messages[array_key_last($request->messages)] ?? null;

        if ($last !== null && $last->toolResults() !== []) {
            yield from $this->say($this->replies->answer($request->messages));

            return;
        }

        $calls = $this->pickTools($last?->text() ?? '');
        if ($calls === []) {
            yield from $this->say($this->replies->help());

            return;
        }

        foreach ($calls as [$name, $input]) {
            yield new ToolCall(new ToolUseBlock('toolu_fake_'.Str::lower(Str::random(12)), $name, $input));
        }
        yield new Finished(StopReason::ToolUse);
    }

    /**
     * Keyword matching standing in for a model's judgement.
     *
     * @return list<array{0: string, 1: array<string, mixed>}>
     */
    public function pickTools(string $text): array
    {
        // "How was my week?" is one question with its own tool.
        if (preg_match('/\b(my week|weekly|week (go|been|review)|how was (this|last) week|(this|last) week (go|been))\b/i', $text, $m)) {
            return [['get_weekly_review', ['week' => stripos($text, 'last week') !== false ? 'last' : 'this']]];
        }

        $calls = [];
        foreach (self::LIFTS as $pattern => $exercise) {
            if (preg_match($pattern, $text)) {
                $calls[] = ['get_exercise_progress', ['exercise' => $exercise]];
            }
        }
        $lift = $calls !== [];

        if (preg_match('/\b(body ?weight|my weight|scale|weigh|losing|lose|gain(ing)?|fat|target weight)\b/i', $text)
            || (! $lift && preg_match('/\b(weight|kg|kilos?)\b/i', $text))) {
            $calls[] = ['get_weight_trend', []];
        }
        if (preg_match('/\b(food|ate|eat(en|ing)?|calories|kcal|protein|carbs|macros|meals?|diet)\b/i', $text)) {
            $calls[] = ['get_food_log', []];
        }
        if (preg_match('/\b(steps?|walk(s|ing|ed)?)\b/i', $text)) {
            $calls[] = ['get_steps_summary', []];
        }
        if (preg_match('/\b(milestones?|trophy|trophies|goals?)\b/i', $text)) {
            $calls[] = ['get_milestones', []];
        }
        // "today" alone means the plan only when nothing more specific was
        // asked ("steps today" is about steps).
        if (preg_match('/\b(plan|what should i (do|train|lift)|workout for today)\b/i', $text)
            || ($calls === [] && preg_match('/\b(today|tonight)\b/i', $text))) {
            $calls[] = ['get_todays_plan', []];
        }
        if (preg_match('/\b(last (workout|session|time|week)|recent(ly)?|this week|history|how many workouts|trained|consisten)/i', $text)
            || (! $lift && preg_match('/\b(progress(ing)?|lifts?|getting stronger|strength)\b/i', $text))) {
            $calls[] = ['get_recent_workouts', ['days' => 14]];
        }

        return $calls;
    }

    /** Streams text a few words at a time, like a real model. */
    private function say(string $text): iterable
    {
        foreach (preg_split('/(?<=\s)/', $text) as $i => $word) {
            if ($this->delayMs > 0 && $i % 3 === 0) {
                usleep($this->delayMs * 1000);
            }
            yield new TextDelta($word);
        }
        yield new Finished(StopReason::EndTurn);
    }
}
