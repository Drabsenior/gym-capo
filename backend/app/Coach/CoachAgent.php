<?php

namespace App\Coach;

use App\Coach\Model\ChatModel;
use App\Coach\Model\ChatRequest;
use App\Coach\Model\Finished;
use App\Coach\Model\Message;
use App\Coach\Model\StopReason;
use App\Coach\Model\TextBlock;
use App\Coach\Model\TextDelta;
use App\Coach\Model\ToolCall;
use App\Coach\Safety\SafetyGuard;
use App\Coach\Tools\ToolRegistry;
use App\Models\CoachConversation;
use App\Models\CoachMessage;
use Generator;
use Illuminate\Support\Str;

/**
 * One reply from the coach: the model talks, asks for tools, reads their
 * results, and talks again until it's done.
 *
 * reply() is a generator. It yields events as they happen, so the
 * controller can stream them to the phone straight away:
 *   ['tool', ['name' => …, 'label' => 'Looking at your Bench Press']]
 *   ['delta', ['text' => 'Your bench ']]
 * and returns the final assistant message when it's finished.
 */
class CoachAgent
{
    public const SYSTEM = <<<'PROMPT'
        You are Gym Capo, a friendly, funny personal gym coach in a mobile app.

        Rules:
        - Every number you state must come from a tool result in this conversation, copied exactly. Never estimate, round, add up or convert numbers yourself; if a tool doesn't give it, don't say it.
        - Look things up before answering questions about the user's training, weight, steps, food, milestones or plan. For a greeting or small talk, just reply; don't look anything up.
        - Say what you're talking about by name (the exercise, the milestone).
        - Write dates the way people say them ("26 January"), never as 2027-01-26.
        - If a tool returns an error or nothing useful, say what you couldn't find.
        - Keep replies short: a few sentences, or a short list. Plain text, no tables or headings.
        - Be warm and a little playful, never shaming about weight or body.
        - You are not a doctor. For pain, injuries, medical conditions or medication, tell the user to see a doctor or pharmacist.
        PROMPT;

    public function __construct(
        private ChatModel $model,
        private ToolRegistry $tools,
        private SafetyGuard $guard,
    ) {}

    /** @return Generator<int, array{0: string, 1: array<string, mixed>}, mixed, CoachMessage> */
    public function reply(CoachConversation $conversation, string $text): Generator
    {
        $user = $conversation->user;
        $this->save($conversation, Message::user($text));
        if ($conversation->title === null) {
            $conversation->update(['title' => Str::limit($text, 70)]);
        }
        $conversation->touch();

        // Safety first, in code, before any model sees the message.
        $verdict = $this->guard->check($text);
        if ($verdict !== null) {
            yield ['delta', ['text' => $verdict->reply]];

            return $this->save(
                $conversation,
                new Message('assistant', [new TextBlock($verdict->reply)]),
                safety: $verdict->category->value,
            );
        }

        $messages = $conversation->history(config('coach.history'));
        $last = null;

        for ($round = 0; $round < config('coach.max_rounds'); $round++) {
            $text = '';
            $calls = [];
            $stop = StopReason::EndTurn;

            foreach ($this->model->stream(new ChatRequest(self::SYSTEM, $messages, $this->tools->definitions())) as $event) {
                match (true) {
                    $event instanceof TextDelta => $text .= $event->text,
                    $event instanceof ToolCall => $calls[] = $event->block,
                    $event instanceof Finished => $stop = $event->reason,
                };
                if ($event instanceof TextDelta) {
                    yield ['delta', ['text' => $event->text]];
                }
            }

            $blocks = array_merge($text === '' ? [] : [new TextBlock($text)], $calls);
            $assistant = new Message('assistant', $blocks);
            $last = $this->save($conversation, $assistant);
            $messages[] = $assistant;

            if ($stop !== StopReason::ToolUse || $calls === []) {
                if ($stop === StopReason::Refusal && $text === '') {
                    return yield from $this->say($conversation, "I can't help with that one, but ask me about your training anytime.");
                }

                return $last;
            }

            // All results go back together, in one message.
            $results = [];
            foreach ($calls as $call) {
                yield ['tool', ['name' => $call->name, 'label' => $this->tools->label($user, $call->name, $call->input)]];
                $results[] = $this->tools->run($user, $call);
            }
            $toolMessage = new Message('user', $results);
            $this->save($conversation, $toolMessage);
            $messages[] = $toolMessage;
        }

        return yield from $this->say($conversation, 'I went down a rabbit hole there 🐇 Could you ask that a little more simply?');
    }

    /** @return Generator<int, array{0: string, 1: array<string, mixed>}, mixed, CoachMessage> */
    private function say(CoachConversation $conversation, string $text): Generator
    {
        yield ['delta', ['text' => $text]];

        return $this->save($conversation, new Message('assistant', [new TextBlock($text)]));
    }

    private function save(CoachConversation $conversation, Message $message, ?string $safety = null): CoachMessage
    {
        return $conversation->messages()->create([
            'role' => $message->role,
            'blocks' => $message->blocksToArray(),
            'safety_category' => $safety,
            'model' => $message->role === 'assistant' ? ($safety ? 'safety_guard' : $this->model->name()) : null,
        ]);
    }
}
