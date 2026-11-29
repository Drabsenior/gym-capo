<?php

namespace App\Review;

use App\Coach\Model\ChatModel;
use App\Coach\Model\ChatRequest;
use App\Coach\Model\Message;
use App\Coach\Model\TextDelta;
use App\Support\Grounding;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Turns a week's numbers into a short, friendly summary with the AI, then
 * checks it in code before anyone sees it. If any check fails (or there's
 * no real model), the template version is used instead.
 */
class ReviewWriter
{
    public const SYSTEM = <<<'PROMPT'
        You write the weekly review in Gym Capo, a friendly, funny gym app.
        You get one week of the user's data as JSON. Write 4 to 6 short sentences of plain text: no headings, lists or emoji spam.

        Rules:
        - Use only numbers that appear in the JSON, copied exactly. Never add up, average, round or convert anything yourself.
        - Cover training (workouts against the plan, and one highlight like a personal record or the busiest muscle), weight against the goal, food and steps, when there is data for them.
        - For anything in changes.alongside, say what moved since it started, using its numbers (for example: "since you started creatine on 1 November, your weight is down 1.8 kg"), and that this happened at the same time, which can't show the change caused it. Never say a supplement or diet change worked, helped or caused anything.
        - Say "estimated max", not "1RM".
        - If food.average_below_safe_minimum is true, say kindly that eating this little works against them and that they should eat at least their target. Never praise eating less.
        - Be warm and a little playful. Never shame anyone about missed workouts, weight or body.
        - Write dates the way people say them ("26 November").
        - End with one small, concrete focus for next week.
        PROMPT;

    private const CAUSAL = '/\b(because of|thanks to|due to|caus(e|ed|es|ing)|working|worked|works|help(s|ed|ing)?|paying off|paid off|results? (of|from)|effect of)\b/i';

    /** "can't show it caused anything" is the disclaimer, not a claim. */
    private const NEGATED = "/\\b(can'?t|cannot|can not|doesn'?t|does not|don'?t|isn'?t|is not|not|no proof|no way)\\b/i";

    private const SAFE_MINIMUM_WORDS = '/\b(minimum|eat more|more food|eat at least|eating enough|not enough|too little|under[- ]?eating)\b/i';

    public function __construct(
        private readonly ChatModel $model,
        private readonly Grounding $grounding,
        private readonly TemplateWriter $template,
    ) {}

    /** @return array{text: string, source: string, model: ?string, rejected: ?string} */
    public function write(array $numbers, string $firstName): array
    {
        if ($this->model->name() === 'fake') {
            return ['text' => $this->template->write($numbers), 'source' => 'template', 'model' => null, 'rejected' => null];
        }

        try {
            $text = $this->ask($numbers, $firstName);
        } catch (Throwable $e) {
            Log::warning('weekly review: model failed', ['error' => $e->getMessage()]);

            return $this->fallback($numbers, 'model error');
        }

        $problem = $this->problem($text, $numbers);
        if ($problem !== null) {
            Log::info('weekly review: AI text rejected', ['why' => $problem, 'text' => $text]);

            return $this->fallback($numbers, $problem);
        }

        return ['text' => $text, 'source' => 'ai', 'model' => $this->model->name(), 'rejected' => null];
    }

    /** Why the text can't be shown, or null if it's fine. */
    public function problem(string $text, array $numbers): ?string
    {
        if (trim($text) === '') {
            return 'empty';
        }
        $ungrounded = $this->grounding->ungrounded($text, $numbers);
        if ($ungrounded !== []) {
            return 'numbers not in the data: '.implode(', ', $ungrounded);
        }

        $names = collect([...$numbers['changes']['alongside'], ...$numbers['changes']['started']])
            ->pluck('name')->filter()->unique();
        foreach (preg_split('/(?<=[.!?])\s+/', $text) as $sentence) {
            $mentions = $names->contains(fn ($name) => stripos($sentence, $name) !== false);
            if ($mentions && preg_match(self::CAUSAL, $sentence) && ! preg_match(self::NEGATED, $sentence)) {
                return "claims a cause: \"{$sentence}\"";
            }
        }

        if ($numbers['food']['average_below_safe_minimum'] && ! preg_match(self::SAFE_MINIMUM_WORDS, $text)) {
            return "doesn't flag eating below the safe minimum";
        }

        return null;
    }

    private function ask(array $numbers, string $firstName): string
    {
        $request = new ChatRequest(
            self::SYSTEM,
            [Message::user("Write {$firstName}'s weekly review from this data:\n".json_encode($numbers, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE))],
            [],
        );

        $text = '';
        foreach ($this->model->stream($request) as $event) {
            if ($event instanceof TextDelta) {
                $text .= $event->text;
            }
        }

        return trim($text);
    }

    private function fallback(array $numbers, string $why): array
    {
        return ['text' => $this->template->write($numbers), 'source' => 'template', 'model' => null, 'rejected' => $why];
    }
}
