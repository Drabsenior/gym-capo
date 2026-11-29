<?php

namespace App\Vision;

/**
 * Hands a video to the vision provider so a model can watch it, and takes
 * it back afterwards. Videos are never kept on our own server.
 */
interface VideoUploader
{
    /**
     * @return array{uri: string, mime: string, name: string}
     *
     * @throws VisionException
     */
    public function upload(string $path, string $mime): array;

    /** Removes it from the provider. Never throws: a leftover file expires on its own. */
    public function delete(string $name): void;
}
