<?php

namespace App\Vision;

/** One photo, what to do with it, and the JSON shape the answer must take. */
final readonly class VisionRequest
{
    /**
     * @param  string  $task  "equipment", "meal", "workout" or "form"; lets the fake answer in kind
     * @param  string  $jpeg  the cleaned image bytes (see ImagePrep), or '' for none
     * @param  array<string, mixed>  $schema  JSON Schema for the answer
     * @param  list<array{uri: string, mime?: string}>  $files  videos uploaded to the
     *                                                          provider, or YouTube links
     */
    public function __construct(
        public string $task,
        public string $system,
        public string $prompt,
        public string $jpeg,
        public array $schema,
        public array $files = [],
    ) {}
}
