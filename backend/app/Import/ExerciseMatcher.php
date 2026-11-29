<?php

namespace App\Import;

use App\Models\Exercise;
use App\Models\User;
use App\Models\WorkoutExercise;
use Illuminate\Support\Collection;

/**
 * "Goblet squat" from a video caption → the Dumbbell Goblet Squat in our
 * library. Deterministic word matching (no AI): the library has 979
 * exercises, and a wrong match is easy to spot and change in the app.
 */
class ExerciseMatcher
{
    private const SYNONYMS = [
        'db' => 'dumbbell', 'dbs' => 'dumbbell', 'bb' => 'barbell', 'kb' => 'kettlebell',
        'rdl' => 'romanian deadlift', 'rdls' => 'romanian deadlift', 'ohp' => 'shoulder press',
        'pushup' => 'push up', 'pullup' => 'pull up', 'chinup' => 'chin up', 'situp' => 'sit up',
        'pulldown' => 'pull down', 'pulldowns' => 'pull down', 'pushups' => 'push up', 'pullups' => 'pull up',
        'chinups' => 'chin up', 'situps' => 'sit up', 'calves' => 'calf', 'biceps' => 'bicep', 'triceps' => 'tricep',
    ];

    private const FILLER = ['the', 'a', 'and', 'with', 'on', 'of', 'for', 'to', 'exercise', 'exercises', 'x'];

    /** @var Collection<int, array{id: int, name: string, category: string, words: list<string>}>|null */
    private ?Collection $library = null;

    /** @return array{exercise: array{id: int, name: string, category: string}|null, match: string} match is exact|close|none */
    public function match(string $name, ?User $user = null): array
    {
        $words = $this->words($name);
        if ($words === []) {
            return ['exercise' => null, 'match' => 'none'];
        }
        $logged = $user ? $this->logged($user) : collect();

        $scored = $this->library()->map(function (array $e) use ($words, $logged) {
            $hits = count(array_intersect($words, $e['words']));

            return [
                ...$e,
                'all' => $hits === count($words),
                'share' => $hits / count($words),
                'extra' => count($e['words']) - $hits,
                'logged' => $logged->contains($e['id']),
            ];
        })->filter(fn ($e) => $e['share'] > 0);

        // Every word found: the user's own exercise first, then the plainest name.
        $exact = $scored->where('all', true)->sortBy([['logged', 'desc'], ['extra', 'asc']])->first();
        if ($exact !== null) {
            return ['exercise' => $this->brief($exact), 'match' => 'exact'];
        }

        $close = $scored->filter(fn ($e) => $e['share'] >= 0.5)->sortBy([['share', 'desc'], ['logged', 'desc'], ['extra', 'asc']])->first();

        return $close === null
            ? ['exercise' => null, 'match' => 'none']
            : ['exercise' => $this->brief($close), 'match' => 'close'];
    }

    /** @return list<string> lower-case word stems, synonyms expanded, filler dropped */
    public function words(string $text): array
    {
        $text = mb_strtolower(preg_replace('/[^\pL\pN ]+/u', ' ', $text));
        $out = [];
        foreach (preg_split('/\s+/', trim($text)) as $w) {
            foreach (explode(' ', self::SYNONYMS[$w] ?? $w) as $part) {
                if ($part === '' || in_array($part, self::FILLER, true) || is_numeric($part)) {
                    continue;
                }
                $out[] = self::singular($part);
            }
        }

        return array_values(array_unique($out));
    }

    /** lunges → lunge, ups → up, flies → fly; press and abs stay as they are. */
    private static function singular(string $w): string
    {
        return match (true) {
            strlen($w) < 3, str_ends_with($w, 'ss'), $w === 'abs' => $w,
            str_ends_with($w, 'ies') && strlen($w) > 4 => substr($w, 0, -3).'y',
            str_ends_with($w, 'sses') => substr($w, 0, -2),
            str_ends_with($w, 's') => substr($w, 0, -1),
            default => $w,
        };
    }

    private function library(): Collection
    {
        return $this->library ??= Exercise::query()
            ->where('name', 'not like', '%(Custom)%')
            ->get(['id', 'name', 'category'])
            ->map(fn (Exercise $e) => ['id' => $e->id, 'name' => $e->name, 'category' => $e->category, 'words' => $this->words($e->name)]);
    }

    /** @return Collection<int, int> exercise ids the user has trained */
    private function logged(User $user): Collection
    {
        return WorkoutExercise::whereHas('workout', fn ($q) => $q->where('user_id', $user->id))->distinct()->pluck('exercise_id');
    }

    private function brief(array $e): array
    {
        return ['id' => $e['id'], 'name' => $e['name'], 'category' => $e['category']];
    }
}
