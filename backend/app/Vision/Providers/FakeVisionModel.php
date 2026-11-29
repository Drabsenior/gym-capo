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
        'workout' => [
            'is_workout' => true,
            'title' => 'Quick leg day',
            'exercises' => [
                ['name' => 'Goblet squat', 'sets' => 3, 'reps' => '12', 'rest_seconds' => 60, 'amounts_given' => true, 'note' => ''],
                ['name' => 'Walking lunges', 'sets' => 3, 'reps' => '10', 'rest_seconds' => 60, 'amounts_given' => false, 'note' => ''],
                ['name' => 'Calf raises', 'sets' => 3, 'reps' => '15', 'rest_seconds' => 45, 'amounts_given' => true, 'note' => 'Pause at the top'],
            ],
            'notes' => '',
        ],
        'form' => [
            'can_see_exercise' => true,
            'matches_exercise' => true,
            'reps_seen' => 5,
            'summary' => 'Solid reps with steady control.',
            'good' => ['Feet stay planted', 'Controlled lowering'],
            'fixes' => [['cue' => 'Keep your chest up at the bottom', 'why' => 'It keeps the bar over your mid-foot.']],
            'stop_signs' => [],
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
