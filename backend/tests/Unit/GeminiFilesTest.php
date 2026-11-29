<?php

namespace Tests\Unit;

use App\Vision\Providers\GeminiFiles;
use App\Vision\VisionException;
use Illuminate\Http\Client\Factory;
use Illuminate\Http\Client\Request;
use PHPUnit\Framework\TestCase;

class GeminiFilesTest extends TestCase
{
    public function test_resumable_upload_then_waits_until_the_video_is_active(): void
    {
        $http = new Factory;
        $http->fake([
            'generativelanguage.googleapis.com/upload/v1beta/files' => $http->response([], 200, ['X-Goog-Upload-URL' => 'https://upload.example/session-1']),
            'upload.example/*' => $http->response(['file' => ['name' => 'files/abc', 'uri' => 'https://g/files/abc', 'mimeType' => 'video/mp4', 'state' => 'PROCESSING']]),
            'generativelanguage.googleapis.com/v1beta/files/abc' => $http->sequence()
                ->push(['name' => 'files/abc', 'uri' => 'https://g/files/abc', 'state' => 'PROCESSING'])
                ->push(['name' => 'files/abc', 'uri' => 'https://g/files/abc', 'mimeType' => 'video/mp4', 'state' => 'ACTIVE']),
        ]);
        $path = tempnam(sys_get_temp_dir(), 'vid');
        file_put_contents($path, str_repeat('v', 1000));

        $file = (new GeminiFiles($http, 'k', pollMs: 1))->upload($path, 'video/mp4');

        $this->assertSame(['uri' => 'https://g/files/abc', 'mime' => 'video/mp4', 'name' => 'files/abc'], $file);
        $http->assertSent(fn (Request $r) => str_ends_with($r->url(), '/upload/v1beta/files')
            && $r->hasHeader('X-Goog-Upload-Command', 'start')
            && $r->hasHeader('X-Goog-Upload-Header-Content-Length', '1000')
            && $r->hasHeader('X-Goog-Upload-Header-Content-Type', 'video/mp4'));
        $http->assertSent(fn (Request $r) => $r->url() === 'https://upload.example/session-1'
            && $r->hasHeader('X-Goog-Upload-Command', 'upload, finalize') && strlen($r->body()) === 1000);
    }

    public function test_a_failed_video_is_an_error(): void
    {
        $http = new Factory;
        $http->fake([
            'generativelanguage.googleapis.com/upload/*' => $http->response([], 200, ['X-Goog-Upload-URL' => 'https://upload.example/s']),
            'upload.example/*' => $http->response(['file' => ['name' => 'files/x', 'state' => 'FAILED']]),
        ]);
        $path = tempnam(sys_get_temp_dir(), 'vid');
        file_put_contents($path, 'v');

        $this->expectException(VisionException::class);
        (new GeminiFiles($http, 'k', pollMs: 1))->upload($path, 'video/mp4');
    }
}
