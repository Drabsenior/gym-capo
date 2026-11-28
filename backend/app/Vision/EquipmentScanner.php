<?php

namespace App\Vision;

/**
 * "What is this machine?" The model only picks a key from our catalog;
 * the how-to, tips and exercises the app shows come from the catalog.
 */
class EquipmentScanner
{
    public const SYSTEM = <<<'TXT'
        You identify gym equipment in photos for a fitness app.
        Pick the single best match from the allowed list. If the photo does not
        show gym equipment, or you cannot tell what it is, answer "unknown".
        If people are in the photo, describe only the equipment, never the people.
        TXT;

    public function __construct(
        private readonly VisionModel $model,
        private readonly EquipmentCatalog $catalog,
    ) {}

    /**
     * @return array{recognized: bool, confidence: string, seen: string, equipment: ?array<string, mixed>, maybe: list<array<string, string>>, model: string}
     *
     * @throws VisionException
     */
    public function scan(string $jpeg): array
    {
        $answer = $this->model->analyze(new VisionRequest(
            task: 'equipment',
            system: self::SYSTEM,
            prompt: $this->prompt(),
            jpeg: $jpeg,
            schema: $this->schema(),
        ));

        return $this->present($answer);
    }

    /** Turns the model's (untrusted) answer into what the app shows. */
    public function present(array $answer): array
    {
        $key = is_string($answer['equipment'] ?? null) && $this->catalog->has($answer['equipment'])
            ? $answer['equipment']
            : null;
        $confidence = in_array($answer['confidence'] ?? null, ['high', 'medium', 'low'], true)
            ? $answer['confidence']
            : 'low';
        $recognized = $key !== null && $confidence !== 'low';

        // Not sure? The best guess becomes the first "is it one of these?" option.
        $maybe = collect([...($recognized ? [] : [$key]), ...(array) ($answer['alternatives'] ?? [])])
            ->filter(fn ($k) => is_string($k) && $this->catalog->has($k) && (! $recognized || $k !== $key))
            ->unique()
            ->take(3)
            ->map(fn (string $k) => $this->catalog->brief($k))
            ->values()
            ->all();

        return [
            'recognized' => $recognized,
            'confidence' => $confidence,
            'seen' => mb_substr(trim((string) (is_string($answer['seen'] ?? null) ? $answer['seen'] : '')), 0, 160),
            'equipment' => $recognized ? $this->catalog->detail($key) : null,
            'maybe' => $maybe,
            'model' => $this->model->name(),
        ];
    }

    private function prompt(): string
    {
        $lines = collect($this->catalog->list())->map(fn (array $e) => "- {$e['key']}: {$e['name']}")->implode("\n");

        return <<<TXT
            Which piece of gym equipment is the main subject of this photo?

            Allowed answers:
            {$lines}
            - unknown: not gym equipment, or impossible to tell

            confidence: "high" if you are sure, "medium" if it is probably right,
            "low" if it is a guess.
            seen: one short sentence about the equipment you see.
            alternatives: up to two other keys it could plausibly be (may be empty).
            TXT;
    }

    /** @return array<string, mixed> */
    private function schema(): array
    {
        $keys = $this->catalog->keys();

        return [
            'type' => 'object',
            'properties' => [
                'equipment' => ['type' => 'string', 'enum' => [...$keys, 'unknown']],
                'confidence' => ['type' => 'string', 'enum' => ['high', 'medium', 'low']],
                'seen' => ['type' => 'string'],
                'alternatives' => ['type' => 'array', 'items' => ['type' => 'string', 'enum' => $keys], 'maxItems' => 2],
            ],
            'required' => ['equipment', 'confidence', 'seen', 'alternatives'],
        ];
    }
}
