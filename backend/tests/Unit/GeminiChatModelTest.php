<?php

namespace Tests\Unit;

use App\Coach\Model\ChatRequest;
use App\Coach\Model\Finished;
use App\Coach\Model\Message;
use App\Coach\Model\ModelUnavailable;
use App\Coach\Model\StopReason;
use App\Coach\Model\TextBlock;
use App\Coach\Model\TextDelta;
use App\Coach\Model\ToolCall;
use App\Coach\Model\ToolDefinition;
use App\Coach\Model\ToolResultBlock;
use App\Coach\Model\ToolUseBlock;
use App\Coach\Providers\GeminiChatModel;
use Illuminate\Http\Client\Factory;
use Illuminate\Http\Client\Request;
use PHPUnit\Framework\TestCase;

class GeminiChatModelTest extends TestCase
{
    private Factory $http;

    protected function setUp(): void
    {
        parent::setUp();
        $this->http = new Factory;
    }

    private function model(): GeminiChatModel
    {
        return new GeminiChatModel($this->http, 'test-key', 'gemini-3.5-flash-lite');
    }

    private function request(array $messages = []): ChatRequest
    {
        return new ChatRequest(
            'Be a coach.',
            $messages ?: [Message::user("How's my bench?")],
            [new ToolDefinition('get_exercise_progress', 'Progress for one lift', ['type' => 'object', 'properties' => ['exercise' => ['type' => 'string']]])],
        );
    }

    /** @param  list<array<string, mixed>>  $chunks */
    private function sse(array $chunks): string
    {
        return implode('', array_map(fn ($c) => 'data: '.json_encode($c)."\r\n\r\n", $chunks));
    }

    private function events(): array
    {
        return iterator_to_array($this->model()->stream($this->request()), false);
    }

    public function test_text_streams_in_pieces_and_ends_the_turn(): void
    {
        $this->http->fake(['*' => $this->http->response($this->sse([
            ['candidates' => [['content' => ['role' => 'model', 'parts' => [['text' => 'Hmm…', 'thought' => true]]]]]],
            ['candidates' => [['content' => ['role' => 'model', 'parts' => [['text' => 'Your bench ']]]]]],
            ['candidates' => [['content' => ['role' => 'model', 'parts' => [['text' => 'is up.']]], 'finishReason' => 'STOP']]],
        ]))]);

        $events = $this->events();

        $this->assertEquals([new TextDelta('Your bench '), new TextDelta('is up.'), new Finished(StopReason::EndTurn)], $events);
        $this->http->assertSent(fn (Request $r) => str_ends_with($r->url(), 'gemini-3.5-flash-lite:streamGenerateContent?alt=sse')
            && $r->hasHeader('x-goog-api-key', 'test-key')
            && $r['systemInstruction']['parts'][0]['text'] === 'Be a coach.'
            && $r['tools'][0]['functionDeclarations'][0]['name'] === 'get_exercise_progress'
            && $r['tools'][0]['functionDeclarations'][0]['parametersJsonSchema']['properties']['exercise']['type'] === 'string'
            && $r['contents'] === [['role' => 'user', 'parts' => [['text' => "How's my bench?"]]]]);
    }

    public function test_a_tool_call_keeps_its_signature_for_next_turn(): void
    {
        $this->http->fake(['*' => $this->http->response($this->sse([
            ['candidates' => [[
                'content' => ['role' => 'model', 'parts' => [[
                    'functionCall' => ['name' => 'get_exercise_progress', 'args' => ['exercise' => 'bench'], 'id' => 'call-1'],
                    'thoughtSignature' => 'sig-abc',
                ]]],
                'finishReason' => 'STOP',
            ]]],
        ]))]);

        [$call, $finished] = $this->events();

        $this->assertInstanceOf(ToolCall::class, $call);
        $this->assertSame(['get_exercise_progress', ['exercise' => 'bench']], [$call->block->name, $call->block->input]);
        $this->assertSame(['gemini_id' => 'call-1', 'thought_signature' => 'sig-abc'], $call->block->meta);
        $this->assertEquals(new Finished(StopReason::ToolUse), $finished);
    }

    public function test_history_sends_signed_calls_back_as_function_parts(): void
    {
        $call = new ToolUseBlock('gm_1', 'get_exercise_progress', ['exercise' => 'bench'], ['gemini_id' => 'call-1', 'thought_signature' => 'sig-abc']);

        $contents = $this->model()->contents([
            Message::user("How's my bench?"),
            new Message('assistant', [$call]),
            new Message('user', [new ToolResultBlock('gm_1', ['best_kg' => 70])]),
        ]);

        $this->assertEquals([
            ['role' => 'user', 'parts' => [['text' => "How's my bench?"]]],
            ['role' => 'model', 'parts' => [[
                'functionCall' => ['name' => 'get_exercise_progress', 'args' => (object) ['exercise' => 'bench'], 'id' => 'call-1'],
                'thoughtSignature' => 'sig-abc',
            ]]],
            ['role' => 'user', 'parts' => [['functionResponse' => ['name' => 'get_exercise_progress', 'response' => ['result' => ['best_kg' => 70]], 'id' => 'call-1']]]],
        ], $contents);
    }

    public function test_unsigned_calls_from_another_model_are_replayed_as_text(): void
    {
        $contents = $this->model()->contents([
            Message::user('Steps?'),
            new Message('assistant', [new TextBlock('Let me look.'), new ToolUseBlock('t1', 'get_steps_summary', [])]),
            new Message('user', [new ToolResultBlock('t1', ['today' => 4200], true)]),
        ]);

        $this->assertSame('(I looked up get_steps_summary with {}.)', $contents[1]['parts'][1]['text']);
        $this->assertSame('Result of get_steps_summary: {"today":4200}', $contents[2]['parts'][0]['text']);
    }

    public function test_blocked_prompts_and_safety_stops_are_refusals(): void
    {
        $this->http->fake(['*' => $this->http->sequence()
            ->push($this->sse([['promptFeedback' => ['blockReason' => 'SAFETY']]]))
            ->push($this->sse([['candidates' => [['content' => ['parts' => []], 'finishReason' => 'SAFETY']]]]))
            ->push($this->sse([['candidates' => [['content' => ['parts' => [['text' => 'Your bench']]], 'finishReason' => 'MAX_TOKENS']]]]))]);

        $this->assertEquals([new Finished(StopReason::Refusal)], $this->events());
        $this->assertEquals([new Finished(StopReason::Refusal)], $this->events());
        $this->assertEquals(new Finished(StopReason::MaxTokens), $this->events()[1]);
    }

    public function test_rate_limits_become_a_message_for_the_user(): void
    {
        $this->http->fake(['*' => $this->http->response(['error' => ['message' => 'quota']], 429)]);

        $this->expectException(ModelUnavailable::class);
        $this->expectExceptionMessage('catching their breath');
        $this->events();
    }
}
