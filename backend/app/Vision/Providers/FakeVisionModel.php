<?php

namespace App\Vision\Providers;

use App\Vision\VisionModel;
use App\Vision\VisionRequest;

/**
 * A stand-in that doesn't look at the photo at all: it gives the same
 * answer for every photo of a kind. The app shows a "demo mode" badge when
 * this answers, so nobody mistakes it for the real thing.
 *
 * Tests pass their own answers, keyed by task, or a closure that gets the
 * request (to fail, or to answer per image).
 */
class FakeVisionModel implements VisionModel
{
    public const DEFAULTS = [
        'equipment' => [
            'equipment' => 'lat_pulldown',
            'confidence' => 'high',
            'seen' => 'A cable machine with a wide bar overhead and a knee pad.',
            'alternatives' => ['seated_cable_row'],
        ],
        'meal' => [
            'is_food' => true,
            'confidence' => 'medium',
            'items' => [
                ['food' => 'Injera', 'name' => 'Injera', 'servings' => 2, 'kcal' => 360, 'protein_g' => 12],
                ['food' => 'Shiro wat', 'name' => 'Shiro wat', 'servings' => 1, 'kcal' => 300, 'protein_g' => 14],
            ],
        ],
    ];

    /** @param  array<string, array<string, mixed>|\Closure(VisionRequest): array<string, mixed>>  $answers */
    public function __construct(private readonly array $answers = []) {}

    public function name(): string
    {
        return 'fake';
    }

    public function analyze(VisionRequest $request): array
    {
        $answer = $this->answers[$request->task] ?? self::DEFAULTS[$request->task] ?? [];

        return $answer instanceof \Closure ? $answer($request) : $answer;
    }
}
