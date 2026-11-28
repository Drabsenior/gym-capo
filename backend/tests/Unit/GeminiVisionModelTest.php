<?php

namespace Tests\Unit;

use App\Vision\Providers\GeminiVisionModel;
use App\Vision\VisionException;
use App\Vision\VisionRequest;
use Illuminate\Http\Client\Factory;
use Illuminate\Http\Client\Request;
use PHPUnit\Framework\TestCase;

class GeminiVisionModelTest extends TestCase
{
    private Factory $http;

    protected function setUp(): void
    {
        parent::setUp();
        $this->http = new Factory;
    }

    private function model(string $key = 'test-key'): GeminiVisionModel
    {
        return new GeminiVisionModel($this->http, $key, 'gemini-3.5-flash-lite');
    }

    private function request(): VisionRequest
    {
        return new VisionRequest('equipment', 'You identify gym equipment.', 'Which one?', "\xFF\xD8jpeg", ['type' => 'object']);
    }

    private function answer(string $text, array $extra = []): array
    {
        return ['candidates' => [['content' => ['parts' => [['text' => $text]]], 'finishReason' => 'STOP', ...$extra]]];
    }

    public function test_it_sends_the_image_and_schema_and_reads_the_json_answer(): void
    {
        $this->http->fake(['*' => $this->http->response($this->answer('{"equipment":"leg_press"}'))]);

        $this->assertSame(['equipment' => 'leg_press'], $this->model()->analyze($this->request()));

        $this->http->assertSent(function (Request $r) {
            return $r->url() === 'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent'
                && $r->hasHeader('x-goog-api-key', 'test-key')
                && $r['systemInstruction']['parts'][0]['text'] === 'You identify gym equipment.'
                && $r['contents'][0]['parts'][0]['inlineData'] === ['mimeType' => 'image/jpeg', 'data' => base64_encode("\xFF\xD8jpeg")]
                && $r['contents'][0]['parts'][1]['text'] === 'Which one?'
                && $r['generationConfig']['responseMimeType'] === 'application/json'
                && $r['generationConfig']['responseJsonSchema'] === ['type' => 'object'];
        });
    }

    public function test_thinking_parts_are_skipped(): void
    {
        $this->http->fake(['*' => $this->http->response(['candidates' => [['content' => ['parts' => [
            ['text' => 'Hmm, a sled…', 'thought' => true],
            ['text' => '{"a":'],
            ['text' => '1}'],
        ]]]]])]);

        $this->assertSame(['a' => 1], $this->model()->analyze($this->request()));
    }

    public function test_rate_limits_and_outages_mean_try_again(): void
    {
        $this->http->fake(['*' => $this->http->response(['error' => ['message' => 'quota']], 429, ['Retry-After' => '17'])]);

        try {
            $this->model()->analyze($this->request());
            $this->fail('expected busy');
        } catch (VisionException $e) {
            $this->assertSame(['busy', 17], [$e->reason, $e->retryAfter]);
        }
    }

    public function test_safety_blocks_are_reported_as_blocked(): void
    {
        $this->http->fake(['*' => $this->http->sequence()
            ->push(['promptFeedback' => ['blockReason' => 'SAFETY']])
            ->push($this->answer('', ['finishReason' => 'IMAGE_SAFETY']))]);

        foreach ([1, 2] as $_) {
            try {
                $this->model()->analyze($this->request());
                $this->fail('expected blocked');
            } catch (VisionException $e) {
                $this->assertSame('blocked', $e->reason);
            }
        }
    }

    public function test_bad_answers_and_errors_fail_with_a_reason(): void
    {
        $this->http->fake(['*' => $this->http->sequence()
            ->push($this->answer('not json'))
            ->push($this->answer('{"cut', ['finishReason' => 'MAX_TOKENS']))
            ->push(['error' => ['message' => 'API key not valid']], 400)]);

        $messages = [];
        foreach ([1, 2, 3] as $_) {
            try {
                $this->model()->analyze($this->request());
            } catch (VisionException $e) {
                $messages[] = [$e->reason, $e->getMessage()];
            }
        }

        $this->assertSame([
            ['failed', "The answer wasn't valid JSON."],
            ['failed', 'The answer was cut off.'],
            ['failed', 'Gemini said 400: API key not valid'],
        ], $messages);
    }

    public function test_no_key_fails_without_calling_out(): void
    {
        $this->http->fake();

        $this->expectExceptionMessage('GEMINI_API_KEY is not set.');
        try {
            $this->model('')->analyze($this->request());
        } finally {
            $this->http->assertNothingSent();
        }
    }
}
