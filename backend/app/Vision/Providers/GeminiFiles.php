<?php

namespace App\Vision\Providers;

use App\Vision\VideoUploader;
use App\Vision\VisionException;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\Factory as Http;
use Illuminate\Http\Client\PendingRequest;
use Illuminate\Http\Client\Response;
use Throwable;

/**
 * Gemini's Files API: a resumable upload (start, then send the bytes and
 * finalise), then wait until the video is processed ("ACTIVE"). Files
 * expire on Google's side after two days; we delete them straight after.
 */
class GeminiFiles implements VideoUploader
{
    private const UPLOAD = 'https://generativelanguage.googleapis.com/upload/v1beta/files';

    private const API = 'https://generativelanguage.googleapis.com/v1beta/';

    public function __construct(
        private readonly Http $http,
        private readonly string $apiKey,
        private readonly int $waitSeconds = 90,
        private readonly int $pollMs = 2000,
    ) {}

    public function upload(string $path, string $mime): array
    {
        if ($this->apiKey === '') {
            throw VisionException::failed('GEMINI_API_KEY is not set.');
        }
        $size = filesize($path);

        try {
            $start = $this->client()->withHeaders([
                'X-Goog-Upload-Protocol' => 'resumable',
                'X-Goog-Upload-Command' => 'start',
                'X-Goog-Upload-Header-Content-Length' => (string) $size,
                'X-Goog-Upload-Header-Content-Type' => $mime,
            ])->post(self::UPLOAD, ['file' => ['display_name' => 'gym-capo-video']]);
            $this->guard($start);
            $url = $start->header('X-Goog-Upload-URL');
            if ($url === '') {
                throw VisionException::failed('Gemini gave no upload URL.');
            }

            $sent = $this->client()->withHeaders([
                'X-Goog-Upload-Offset' => '0',
                'X-Goog-Upload-Command' => 'upload, finalize',
            ])->timeout(120)->withBody(fopen($path, 'r'), $mime)->post($url);
            $this->guard($sent);
            $file = $sent->json('file') ?? [];
        } catch (ConnectionException) {
            throw VisionException::busy();
        }

        $file = $this->waitUntilActive($file);

        return ['uri' => $file['uri'], 'mime' => $file['mimeType'] ?? $mime, 'name' => $file['name']];
    }

    public function delete(string $name): void
    {
        try {
            $this->client()->delete(self::API.$name);
        } catch (Throwable) {
            // It expires by itself.
        }
    }

    /** Videos are processed after upload; the model can only use them once ACTIVE. */
    private function waitUntilActive(array $file): array
    {
        $deadline = microtime(true) + $this->waitSeconds;
        while (($file['state'] ?? 'ACTIVE') === 'PROCESSING') {
            if (microtime(true) > $deadline) {
                $this->delete($file['name']);
                throw VisionException::failed('The video took too long to process.');
            }
            usleep($this->pollMs * 1000);
            $file = $this->client()->get(self::API.$file['name'])->json() ?? $file;
        }
        if (($file['state'] ?? null) === 'FAILED' || ! isset($file['uri'], $file['name'])) {
            throw VisionException::failed('Gemini couldn\'t read that video.');
        }

        return $file;
    }

    private function client(): PendingRequest
    {
        return $this->http->withHeaders(['x-goog-api-key' => $this->apiKey])->timeout(30);
    }

    private function guard(Response $r): void
    {
        if ($r->status() === 429 || $r->serverError()) {
            throw VisionException::busy();
        }
        if ($r->failed()) {
            throw VisionException::failed("Gemini upload said {$r->status()}: ".$r->json('error.message', $r->reason()));
        }
    }
}
