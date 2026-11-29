<?php

namespace App\Vision\Providers;

use App\Vision\VideoUploader;

/** Pretends to upload: for tests and demo mode. Remembers what it was given. */
class FakeVideoUploader implements VideoUploader
{
    /** @var list<string> */
    public array $uploaded = [];

    /** @var list<string> */
    public array $deleted = [];

    public function upload(string $path, string $mime): array
    {
        $this->uploaded[] = $path;

        return ['uri' => 'fake://videos/'.count($this->uploaded), 'mime' => $mime, 'name' => 'files/fake-'.count($this->uploaded)];
    }

    public function delete(string $name): void
    {
        $this->deleted[] = $name;
    }
}
