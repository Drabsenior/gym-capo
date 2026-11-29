<?php

namespace App\Coach\Providers;

use App\Coach\Model\ChatModel;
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
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\Factory as Http;
use Illuminate\Support\Str;
use Psr\Http\Message\StreamInterface;
use RuntimeException;

/**
 * The coach on Google Gemini, streamed over server-sent events
 * (streamGenerateContent?alt=sse), translating our blocks to Gemini's:
 *
 *   text         → {text}
 *   tool_use     → {functionCall: {name, args, id?}, thoughtSignature?}
 *   tool_result  → {functionResponse: {name, response, id?}}
 *
 * Gemini signs its tool calls (thoughtSignature) and wants the signature
 * back in the history; it's kept in the block's meta. Tool exchanges from
 * another model (no signature) are replayed as plain text instead.
 */
class GeminiChatModel implements ChatModel
{
    private const URL = 'https://generativelanguage.googleapis.com/v1beta/models/%s:streamGenerateContent?alt=sse';

    private const REFUSALS = ['SAFETY', 'PROHIBITED_CONTENT', 'BLOCKLIST', 'SPII', 'RECITATION', 'IMAGE_SAFETY'];

    public function __construct(
        private readonly Http $http,
        private readonly string $apiKey,
        private readonly string $model,
        private readonly int $timeout = 60,
    ) {}

    public function name(): string
    {
        return $this->model;
    }

    public function stream(ChatRequest $request): iterable
    {
        if ($this->apiKey === '') {
            throw new RuntimeException('GEMINI_API_KEY is not set.');
        }

        try {
            $response = $this->http
                ->withHeaders(['x-goog-api-key' => $this->apiKey])
                ->withOptions(['stream' => true])
                ->timeout($this->timeout)
                ->post(sprintf(self::URL, $this->model), $this->body($request));
        } catch (ConnectionException) {
            throw ModelUnavailable::down();
        }

        if ($response->status() === 429) {
            throw ModelUnavailable::busy();
        }
        if ($response->status() >= 500) {
            throw ModelUnavailable::down();
        }
        if ($response->failed()) {
            throw new RuntimeException("Gemini said {$response->status()}: ".$response->json('error.message', $response->body()));
        }

        $called = false;
        $finish = null;
        foreach ($this->chunks($response->toPsrResponse()->getBody()) as $chunk) {
            if (isset($chunk['promptFeedback']['blockReason'])) {
                yield new Finished(StopReason::Refusal);

                return;
            }
            $candidate = $chunk['candidates'][0] ?? [];
            foreach ($candidate['content']['parts'] ?? [] as $part) {
                if (isset($part['functionCall'])) {
                    $called = true;
                    yield new ToolCall($this->toolUse($part));
                } elseif (($part['text'] ?? '') !== '' && ! ($part['thought'] ?? false)) {
                    yield new TextDelta($part['text']);
                }
            }
            $finish = $candidate['finishReason'] ?? $finish;
        }

        yield new Finished(match (true) {
            $called => StopReason::ToolUse,
            in_array($finish, self::REFUSALS, true) => StopReason::Refusal,
            $finish === 'MAX_TOKENS' => StopReason::MaxTokens,
            default => StopReason::EndTurn,
        });
    }

    /** @return array<string, mixed> */
    public function body(ChatRequest $request): array
    {
        $body = [
            'systemInstruction' => ['parts' => [['text' => $request->system]]],
            'contents' => $this->contents($request->messages),
            'generationConfig' => ['maxOutputTokens' => 2048],
        ];
        if ($request->tools !== []) {
            $body['tools'] = [[
                'functionDeclarations' => array_map(fn (ToolDefinition $t) => [
                    'name' => $t->name,
                    'description' => $t->description,
                    'parametersJsonSchema' => $t->inputSchema,
                ], $request->tools),
            ]];
        }

        return $body;
    }

    /**
     * @param  list<Message>  $messages
     * @return list<array<string, mixed>>
     */
    public function contents(array $messages): array
    {
        // Which call each result answers, and whether that call was signed.
        $calls = [];
        foreach ($messages as $m) {
            foreach ($m->toolUses() as $use) {
                $calls[$use->id] = $use;
            }
        }
        $signed = fn (ToolUseBlock $u) => isset($u->meta['thought_signature']);

        $contents = [];
        foreach ($messages as $m) {
            $parts = [];
            foreach ($m->blocks as $block) {
                $parts[] = match (true) {
                    $block instanceof TextBlock => ['text' => $block->text],
                    $block instanceof ToolUseBlock && $signed($block) => array_filter([
                        'functionCall' => array_filter([
                            'name' => $block->name,
                            'args' => (object) $block->input,
                            'id' => $block->meta['gemini_id'] ?? null,
                        ], fn ($v) => $v !== null),
                        'thoughtSignature' => $block->meta['thought_signature'],
                    ]),
                    $block instanceof ToolUseBlock => ['text' => "(I looked up {$block->name} with ".json_encode((object) $block->input).'.)'],
                    $block instanceof ToolResultBlock && isset($calls[$block->toolUseId]) && $signed($calls[$block->toolUseId]) => [
                        'functionResponse' => array_filter([
                            'name' => $calls[$block->toolUseId]->name,
                            'response' => $block->isError ? ['error' => $block->content] : ['result' => $block->content],
                            'id' => $calls[$block->toolUseId]->meta['gemini_id'] ?? null,
                        ], fn ($v) => $v !== null),
                    ],
                    $block instanceof ToolResultBlock => ['text' => 'Result of '.($calls[$block->toolUseId]->name ?? 'a lookup').': '.json_encode($block->content)],
                };
            }
            if ($parts !== []) {
                $contents[] = ['role' => $m->role === 'assistant' ? 'model' : 'user', 'parts' => $parts];
            }
        }

        return $contents;
    }

    private function toolUse(array $part): ToolUseBlock
    {
        $call = $part['functionCall'];

        return new ToolUseBlock(
            'gm_'.Str::lower(Str::random(12)),
            (string) $call['name'],
            (array) ($call['args'] ?? []),
            array_filter([
                'gemini_id' => $call['id'] ?? null,
                'thought_signature' => $part['thoughtSignature'] ?? null,
            ], fn ($v) => $v !== null),
        );
    }

    /**
     * The JSON object on each "data:" line, as it arrives.
     *
     * @return \Generator<int, array<string, mixed>>
     */
    private function chunks(StreamInterface $body): \Generator
    {
        $buffer = '';
        while (! $body->eof()) {
            $buffer .= $body->read(1024);
            while (($newline = strpos($buffer, "\n")) !== false) {
                $line = rtrim(substr($buffer, 0, $newline), "\r");
                $buffer = substr($buffer, $newline + 1);
                if (str_starts_with($line, 'data:')) {
                    $json = json_decode(trim(substr($line, 5)), true);
                    if (is_array($json)) {
                        yield $json;
                    }
                }
            }
        }
        if (str_starts_with(trim($buffer), 'data:')) {
            $json = json_decode(trim(substr(trim($buffer), 5)), true);
            if (is_array($json)) {
                yield $json;
            }
        }
    }
}
