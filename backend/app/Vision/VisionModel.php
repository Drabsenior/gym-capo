<?php

namespace App\Vision;

/**
 * Anything that can look at a photo and answer in JSON that fits a schema.
 *
 * The scanners only use this interface, so the provider (a scripted fake
 * in tests, Gemini's free tier for now, Claude later) is a config change.
 */
interface VisionModel
{
    /** A short id saved with results and shown in eval reports, e.g. "gemini-3.5-flash-lite". */
    public function name(): string;

    /**
     * @return array<string, mixed> the decoded JSON answer, not yet trusted:
     *                              callers validate every field
     *
     * @throws VisionException when the model is busy, refuses or fails
     */
    public function analyze(VisionRequest $request): array;
}
