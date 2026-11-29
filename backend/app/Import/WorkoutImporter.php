<?php

namespace App\Import;

use App\Models\User;
use App\Services\ImagePrep;
use App\Vision\VideoUploader;
use App\Vision\VisionException;
use App\Vision\VisionModel;
use App\Vision\VisionRequest;
use RuntimeException;

/**
 * A video someone else made → a draft routine. The model reads what it can
 * (a caption and thumbnail, a YouTube video, or a saved video file); code
 * matches its exercise names to our library. Nothing is saved here: the
 * user checks the draft first (Principle 2).
 */
class WorkoutImporter
{
    public const MAX_EXERCISES = 15;

    public const SYSTEM = <<<'TXT'
        You turn workout videos and their captions into a workout plan for a gym app.
        List only exercises that are shown or named. Never invent exercises.
        Use the sets, reps and rest given in the video or caption; when they're not given,
        use 3 sets of 10 and set amounts_given to false.
        reps is a short string: "10", "8-12", "30s" or "AMRAP".
        If this isn't a workout (a dance, a vlog, food), set is_workout to false.
        TXT;

    public function __construct(
        private readonly VisionModel $model,
        private readonly VideoUploader $uploader,
        private readonly LinkPreview $links,
        private readonly ExerciseMatcher $matcher,
        private readonly ImagePrep $prep,
    ) {}

    /** @throws VisionException */
    public function fromLink(User $user, string $url, ?string $caption = null): array
    {
        $preview = $this->links->fetch($url);
        $text = trim(implode("\n", array_filter([$preview['caption'], $caption])));
        $youtube = $preview['platform'] === 'youtube';
        $thumb = $youtube ? null : $this->links->thumbnail($preview['thumbnail']);

        if ($text === '' && $thumb === null && ! $youtube) {
            throw VisionException::failed('no_caption');
        }

        $jpeg = '';
        if ($thumb !== null) {
            try {
                $jpeg = $this->prep->jpeg($thumb, 1024, 80)['jpeg'];
            } catch (RuntimeException) {
                // No usable thumbnail; the caption will do.
            }
        }

        $draft = $this->ask(
            prompt: "A {$preview['platform']} post".($preview['author'] ? " by {$preview['author']}" : '').".\n"
                .($text !== '' ? "Caption:\n{$text}\n" : "No caption.\n")
                .($jpeg !== '' ? "The image is the video's thumbnail.\n" : '')
                .($youtube ? "Watch the video.\n" : '')
                .'Write the workout plan.',
            jpeg: $jpeg,
            files: $youtube ? [['uri' => $url]] : [],
        );

        return $this->finish($user, $draft, [
            'source' => $preview['platform'] ?? 'manual',
            'source_url' => $url,
            'source_author' => $preview['author'],
            'caption' => $preview['caption'],
        ]);
    }

    /** A video file saved from TikTok (or anywhere). It's deleted from the provider after. */
    public function fromVideo(User $user, string $path, string $mime): array
    {
        $file = $this->uploader->upload($path, $mime);
        try {
            $draft = $this->ask('Watch this workout video and write the workout plan it shows.', '', [['uri' => $file['uri'], 'mime' => $file['mime']]]);
        } finally {
            $this->uploader->delete($file['name']);
        }

        return $this->finish($user, $draft, ['source' => 'video', 'source_url' => null, 'source_author' => null, 'caption' => null]);
    }

    private function ask(string $prompt, string $jpeg, array $files): array
    {
        return $this->model->analyze(new VisionRequest('workout', self::SYSTEM, $prompt, $jpeg, $this->schema(), $files));
    }

    /** Checks the model's answer and matches each exercise to the library. */
    public function finish(User $user, array $answer, array $source): array
    {
        $exercises = [];
        foreach (array_slice((array) ($answer['exercises'] ?? []), 0, self::MAX_EXERCISES) as $raw) {
            $name = is_array($raw) ? mb_substr(trim((string) ($raw['name'] ?? '')), 0, 80) : '';
            if ($name === '') {
                continue;
            }
            $match = $this->matcher->match($name, $user);
            $exercises[] = [
                'name' => $name,
                'exercise' => $match['exercise'],
                'match' => $match['match'],
                'sets' => min(10, max(1, (int) ($raw['sets'] ?? 3))),
                'reps' => $this->reps($raw['reps'] ?? null),
                'rest_seconds' => is_numeric($raw['rest_seconds'] ?? null) ? min(600, max(0, (int) $raw['rest_seconds'])) : null,
                'amounts_given' => (bool) ($raw['amounts_given'] ?? false),
                'note' => mb_substr(trim((string) ($raw['note'] ?? '')), 0, 160) ?: null,
            ];
        }

        return [
            'is_workout' => ($answer['is_workout'] ?? true) !== false && $exercises !== [],
            'title' => mb_substr(trim((string) ($answer['title'] ?? '')), 0, 80) ?: 'Imported workout',
            'exercises' => $exercises,
            'notes' => mb_substr(trim((string) ($answer['notes'] ?? '')), 0, 500) ?: null,
            ...$source,
            'model' => $this->model->name(),
        ];
    }

    private function reps(mixed $v): string
    {
        $v = strtolower(trim((string) $v));

        return preg_match('/^(\d{1,3}(-\d{1,3})?|\d{1,3}s|amrap)$/', $v) ? $v : '10';
    }

    private function schema(): array
    {
        return [
            'type' => 'object',
            'properties' => [
                'is_workout' => ['type' => 'boolean'],
                'title' => ['type' => 'string'],
                'exercises' => [
                    'type' => 'array',
                    'maxItems' => self::MAX_EXERCISES,
                    'items' => [
                        'type' => 'object',
                        'properties' => [
                            'name' => ['type' => 'string'],
                            'sets' => ['type' => 'integer', 'minimum' => 1, 'maximum' => 10],
                            'reps' => ['type' => 'string'],
                            'rest_seconds' => ['type' => 'integer', 'minimum' => 0, 'maximum' => 600],
                            'amounts_given' => ['type' => 'boolean'],
                            'note' => ['type' => 'string'],
                        ],
                        'required' => ['name', 'sets', 'reps', 'amounts_given'],
                    ],
                ],
                'notes' => ['type' => 'string'],
            ],
            'required' => ['is_workout', 'title', 'exercises'],
        ];
    }
}
