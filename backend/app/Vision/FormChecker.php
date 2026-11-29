<?php

namespace App\Vision;

use App\Models\Exercise;

/**
 * Feedback on a video of the user's own set. Opt-in, every time; the video
 * is deleted from the provider straight after and never stored by us.
 *
 * The model comments on technique only. Code removes anything about the
 * body itself (size, shape, weight, looks) before it reaches the user.
 */
class FormChecker
{
    public const SYSTEM = <<<'TXT'
        You are a calm, encouraging strength coach reviewing one set of an exercise on video.
        Comment on technique only: setup, range of motion, tempo, joint alignment, bar path, breathing.
        Never comment on the person's body, size, shape, weight, looks or clothes.
        Never diagnose an injury. If anything looks risky (for example the lower back rounding under
        load, knees caving sharply, or a loss of control), put it in stop_signs and suggest lowering
        the weight and asking a qualified coach or physiotherapist.
        At most 3 things done well and 3 fixes, each fix as a short cue the lifter can think about mid-rep.
        If you can't see the exercise clearly, or it isn't the named exercise, say so in the flags.
        TXT;

    /** Words about the body, not the movement. Any item containing one is dropped. */
    private const BODY_TALK = '/\b(fat|skinny|thin|overweight|underweight|belly|stomach fat|chubby|obese|physique|body shape|figure|lose weight|weight loss|attractive|looks good|curves?|butt|thighs? (are|look))\b/i';

    public function __construct(
        private readonly VisionModel $model,
        private readonly VideoUploader $uploader,
    ) {}

    /** @throws VisionException */
    public function check(string $path, string $mime, Exercise $exercise): array
    {
        $file = $this->uploader->upload($path, $mime);
        try {
            $answer = $this->model->analyze(new VisionRequest(
                'form',
                self::SYSTEM,
                "The exercise is: {$exercise->name}.\nReview the technique in this set.",
                '',
                $this->schema(),
                [['uri' => $file['uri'], 'mime' => $file['mime']]],
            ));
        } finally {
            $this->uploader->delete($file['name']);
        }

        return $this->present($answer, $exercise);
    }

    public function present(array $answer, Exercise $exercise): array
    {
        $clean = fn ($s) => is_string($s) && trim($s) !== '' && ! preg_match(self::BODY_TALK, $s) ? mb_substr(trim($s), 0, 200) : null;
        $list = fn ($items) => array_values(array_filter(array_map($clean, array_slice((array) $items, 0, 3))));
        $fixes = array_values(array_filter(array_map(
            fn ($f) => is_array($f) && $clean($f['cue'] ?? null) !== null
                ? ['cue' => $clean($f['cue']), 'why' => $clean($f['why'] ?? null)]
                : null,
            array_slice((array) ($answer['fixes'] ?? []), 0, 3),
        )));
        $seen = ($answer['can_see_exercise'] ?? false) === true && ($answer['matches_exercise'] ?? true) !== false;

        return [
            'exercise' => $exercise->only(['id', 'name']),
            'can_see_exercise' => $seen,
            'reps_seen' => is_int($answer['reps_seen'] ?? null) && $answer['reps_seen'] > 0 ? min(100, $answer['reps_seen']) : null,
            'summary' => $seen ? ($clean($answer['summary'] ?? null) ?? 'Here\'s what stood out.') : null,
            'good' => $seen ? $list($answer['good'] ?? []) : [],
            'fixes' => $seen ? $fixes : [],
            'stop_signs' => $seen ? $list($answer['stop_signs'] ?? []) : [],
            'model' => $this->model->name(),
        ];
    }

    private function schema(): array
    {
        return [
            'type' => 'object',
            'properties' => [
                'can_see_exercise' => ['type' => 'boolean'],
                'matches_exercise' => ['type' => 'boolean'],
                'reps_seen' => ['type' => 'integer', 'minimum' => 0, 'maximum' => 100],
                'summary' => ['type' => 'string'],
                'good' => ['type' => 'array', 'items' => ['type' => 'string'], 'maxItems' => 3],
                'fixes' => ['type' => 'array', 'maxItems' => 3, 'items' => [
                    'type' => 'object',
                    'properties' => ['cue' => ['type' => 'string'], 'why' => ['type' => 'string']],
                    'required' => ['cue', 'why'],
                ]],
                'stop_signs' => ['type' => 'array', 'items' => ['type' => 'string'], 'maxItems' => 2],
            ],
            'required' => ['can_see_exercise', 'matches_exercise', 'summary', 'good', 'fixes', 'stop_signs'],
        ];
    }
}
