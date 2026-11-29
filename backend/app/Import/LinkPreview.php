<?php

namespace App\Import;

use Illuminate\Http\Client\Factory as Http;
use Throwable;

/**
 * What a shared link says about its video, from the platform's public
 * oEmbed endpoint (the official way to embed a post): caption, author and
 * thumbnail. No scraping, no downloading the video.
 */
class LinkPreview
{
    private const OEMBED = [
        'tiktok' => 'https://www.tiktok.com/oembed',
        'youtube' => 'https://www.youtube.com/oembed',
    ];

    public function __construct(private readonly Http $http) {}

    /** "tiktok", "youtube", "instagram" or null for anything else. */
    public static function platform(string $url): ?string
    {
        $host = strtolower((string) parse_url($url, PHP_URL_HOST));
        $host = preg_replace('/^(www|m|vm|vt)\./', '', $host);

        return match (true) {
            $host === 'tiktok.com' => 'tiktok',
            in_array($host, ['youtube.com', 'youtu.be'], true) => 'youtube',
            $host === 'instagram.com' => 'instagram',
            default => null,
        };
    }

    /** @return array{platform: string, url: string, caption: ?string, author: ?string, thumbnail: ?string} */
    public function fetch(string $url): array
    {
        $platform = self::platform($url);
        $preview = ['platform' => $platform, 'url' => $url, 'caption' => null, 'author' => null, 'thumbnail' => null];
        if (! isset(self::OEMBED[$platform])) {
            return $preview; // Instagram's oEmbed needs an app token; the user pastes the caption instead.
        }

        try {
            $r = $this->http->timeout(10)->acceptJson()->get(self::OEMBED[$platform], ['url' => $url, 'format' => 'json']);
            if ($r->successful()) {
                $preview['caption'] = mb_substr(trim((string) $r->json('title')), 0, 2000) ?: null;
                $preview['author'] = mb_substr(trim((string) $r->json('author_name')), 0, 120) ?: null;
                $preview['thumbnail'] = $r->json('thumbnail_url');
            }
        } catch (Throwable) {
            // A private or deleted post: carry on with what the user typed.
        }

        return $preview;
    }

    /** The thumbnail's bytes, or null. */
    public function thumbnail(?string $url): ?string
    {
        if ($url === null || ! str_starts_with($url, 'https://')) {
            return null;
        }
        try {
            $r = $this->http->timeout(10)->get($url);

            return $r->successful() && strlen($r->body()) < 5_000_000 ? $r->body() : null;
        } catch (Throwable) {
            return null;
        }
    }
}
