<?php

namespace App\Vision\Providers;

use App\Vision\VisionException;
use App\Vision\VisionModel;
use App\Vision\VisionRequest;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\Factory as Http;

/**
 * Google's Gemini through its REST generateContent endpoint, with the
 * answer constrained to our JSON schema.
 *
 * Free-tier note: Google may use what's sent on the free tier to improve
 * its products. Only gym-equipment and plate photos come here; body
 * photos never do (Principle 3).
 */
class GeminiVisionModel implements VisionModel
{
    private const URL = 'https://generativelanguage.googleapis.com/v1beta/models/%s:generateContent';

    public function __construct(
        private readonly Http $http,
        private readonly string $apiKey,
        private readonly string $model,
        private readonly int $timeout = 30,
    ) {}

    public function name(): string
    {
        return $this->model;
    }

    public function analyze(VisionRequest $request): array
    {
        if ($this->apiKey === '') {
            throw VisionException::failed('GEMINI_API_KEY is not set.');
        }

        try {
            $response = $this->http
                ->withHeaders(['x-goog-api-key' => $this->apiKey])
                // Video takes longer to watch than a photo to see.
                ->timeout($request->files === [] ? $this->timeout : max($this->timeout, 120))
                ->acceptJson()
                ->post(sprintf(self::URL, $this->model), [
                    'systemInstruction' => ['parts' => [['text' => $request->system]]],
                    'contents' => [[
                        'role' => 'user',
                        'parts' => [
                            ...array_map(fn (array $f) => ['fileData' => array_filter([
                                'mimeType' => $f['mime'] ?? null,
                                'fileUri' => $f['uri'],
                            ])], $request->files),
                            ...($request->jpeg === '' ? [] : [['inlineData' => ['mimeType' => 'image/jpeg', 'data' => base64_encode($request->jpeg)]]]),
                            ['text' => $request->prompt],
                        ],
                    ]],
                    'generationConfig' => [
                        'responseMimeType' => 'application/json',
                        'responseJsonSchema' => $request->schema,
                        'maxOutputTokens' => 2048,
                    ],
                ]);
        } catch (ConnectionException) {
            throw VisionException::busy();
        }

        if ($response->status() === 429 || $response->status() >= 500) {
            $retry = $response->header('Retry-After');

            throw VisionException::busy($retry !== '' ? (int) $retry : null);
        }
        if ($response->failed()) {
            $message = (string) $response->json('error.message', $response->reason());

            throw VisionException::failed("Gemini said {$response->status()}: {$message}");
        }

        if ($response->json('promptFeedback.blockReason') !== null) {
            throw VisionException::blocked();
        }
        $candidate = $response->json('candidates.0') ?? [];
        $finish = $candidate['finishReason'] ?? null;
        if (in_array($finish, ['SAFETY', 'IMAGE_SAFETY', 'PROHIBITED_CONTENT', 'BLOCKLIST', 'SPII'], true)) {
            throw VisionException::blocked();
        }

        // The answer is the text parts joined; thinking parts are skipped.
        $text = collect($candidate['content']['parts'] ?? [])
            ->reject(fn (array $part) => $part['thought'] ?? false)
            ->pluck('text')
            ->implode('');
        $json = json_decode($text, true);
        if (! is_array($json)) {
            throw VisionException::failed($finish === 'MAX_TOKENS'
                ? 'The answer was cut off.'
                : "The answer wasn't valid JSON.");
        }

        return $json;
    }
}
