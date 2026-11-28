<?php

namespace App\Vision;

use App\Models\Food;
use Illuminate\Support\Collection;

/**
 * "What's on my plate?" The model names the foods and guesses portions;
 * for anything in our catalog the calories come from the catalog times the
 * portion, not from the model. Foods we don't know keep the model's rough
 * estimate, clearly marked. Nothing is logged until the user confirms.
 */
class MealScanner
{
    public const MAX_ITEMS = 8;

    public const SYSTEM = <<<'TXT'
        You identify foods in meal photos for a fitness app's food diary,
        including Ethiopian dishes. Name each separate food on the plate and
        estimate the portion. Prefer a food from the list when it is the same
        dish. Estimates are fine; the user corrects them before saving.
        If the photo does not show food or drink, set is_food to false.
        TXT;

    public function __construct(private readonly VisionModel $model) {}

    /** @throws VisionException */
    public function scan(string $jpeg): array
    {
        $foods = Food::orderBy('category')->orderBy('name')->get();

        $answer = $this->model->analyze(new VisionRequest(
            task: 'meal',
            system: self::SYSTEM,
            prompt: $this->prompt($foods),
            jpeg: $jpeg,
            schema: $this->schema($foods),
        ));

        return $this->present($answer, $foods);
    }

    /**
     * @param  Collection<int, Food>  $foods
     * @return array{is_food: bool, confidence: string, items: list<array<string, mixed>>, totals: array{kcal: int, protein_g: float}, model: string}
     */
    public function present(array $answer, Collection $foods): array
    {
        $byName = $foods->keyBy(fn (Food $f) => mb_strtolower($f->name));
        $items = [];

        foreach (array_slice((array) ($answer['items'] ?? []), 0, self::MAX_ITEMS * 2) as $raw) {
            if (! is_array($raw)) {
                continue;
            }
            $food = $byName[mb_strtolower(trim((string) ($raw['food'] ?? '')))] ?? null;
            $item = $food ? $this->fromCatalog($food, $raw) : $this->estimated($raw);
            if ($item === null) {
                continue;
            }

            // The same catalog food twice (two injera pieces listed apart) becomes one line.
            $same = $food ? collect($items)->search(fn ($i) => $i['food_id'] === $food->id) : false;
            if ($same !== false) {
                $items[$same] = $this->fromCatalog($food, ['servings' => $items[$same]['servings'] + $item['servings']]);
            } else {
                $items[] = $item;
            }
        }
        $items = array_slice($items, 0, self::MAX_ITEMS);
        $isFood = ($answer['is_food'] ?? true) !== false && $items !== [];

        return [
            'is_food' => $isFood,
            'confidence' => in_array($answer['confidence'] ?? null, ['high', 'medium', 'low'], true) ? $answer['confidence'] : 'low',
            'items' => $isFood ? $items : [],
            'totals' => [
                'kcal' => $isFood ? array_sum(array_column($items, 'kcal')) : 0,
                'protein_g' => $isFood ? round(array_sum(array_column($items, 'protein_g')), 1) : 0.0,
            ],
            'model' => $this->model->name(),
        ];
    }

    /** Catalog nutrition times the portion; the model's own numbers are ignored. */
    private function fromCatalog(Food $food, array $raw): array
    {
        $servings = self::servings($raw['servings'] ?? 1);
        $per = [
            'kcal' => $food->kcal,
            'protein_g' => $food->protein_g,
            'carbs_g' => $food->carbs_g,
            'fat_g' => $food->fat_g,
        ];

        return [
            'food_id' => $food->id,
            'name' => $food->name,
            'emoji' => $food->emoji,
            'serving' => $food->serving,
            'servings' => $servings,
            ...self::scale($per, $servings),
            'per_serving' => $per,
            'source' => 'catalog',
        ];
    }

    /** A food we don't know: the model's rough guess, kept within sane bounds. */
    private function estimated(array $raw): ?array
    {
        $name = mb_substr(trim((string) ($raw['name'] ?? '')), 0, 60);
        if ($name === '' || ! is_numeric($raw['kcal'] ?? null)) {
            return null;
        }
        $per = [
            'kcal' => (int) min(2000, max(0, round((float) $raw['kcal']))),
            'protein_g' => round(min(150, max(0, (float) ($raw['protein_g'] ?? 0))), 1),
            'carbs_g' => 0.0,
            'fat_g' => 0.0,
        ];

        return [
            'food_id' => null,
            'name' => $name,
            'emoji' => '🍽️',
            'serving' => 'the portion in the photo',
            'servings' => 1.0,
            ...$per,
            'per_serving' => $per,
            'source' => 'ai_estimate',
        ];
    }

    /** Quarter servings from ¼ to 5, like the app's ruler. */
    public static function servings(mixed $value): float
    {
        $v = is_numeric($value) ? (float) $value : 1.0;

        return min(5.0, max(0.25, round($v * 4) / 4));
    }

    /** @param  array{kcal: int, protein_g: float, carbs_g: float, fat_g: float}  $per */
    private static function scale(array $per, float $servings): array
    {
        return [
            'kcal' => (int) round($per['kcal'] * $servings),
            'protein_g' => round($per['protein_g'] * $servings, 1),
            'carbs_g' => round($per['carbs_g'] * $servings, 1),
            'fat_g' => round($per['fat_g'] * $servings, 1),
        ];
    }

    /** @param  Collection<int, Food>  $foods */
    private function prompt(Collection $foods): string
    {
        $lines = $foods->map(fn (Food $f) => "- {$f->name} (1 serving = {$f->serving})")->implode("\n");

        return <<<TXT
            List the foods and drinks in this photo (at most 8).

            Known foods, with what one serving means:
            {$lines}

            For each item:
            - food: the matching name from the list, or "Other"
            - name: what it is, in a few words
            - servings: how many servings of the listed size are visible, in
              steps of 0.25 (for "Other", use 1 for the whole portion)
            - kcal and protein_g: your estimate for the whole visible portion

            A plate of injera with stews is usually several items: the injera
            plus each wat or side.
            TXT;
    }

    /** @param  Collection<int, Food>  $foods */
    private function schema(Collection $foods): array
    {
        return [
            'type' => 'object',
            'properties' => [
                'is_food' => ['type' => 'boolean'],
                'confidence' => ['type' => 'string', 'enum' => ['high', 'medium', 'low']],
                'items' => [
                    'type' => 'array',
                    'maxItems' => self::MAX_ITEMS,
                    'items' => [
                        'type' => 'object',
                        'properties' => [
                            'food' => ['type' => 'string', 'enum' => [...$foods->pluck('name')->all(), 'Other']],
                            'name' => ['type' => 'string'],
                            'servings' => ['type' => 'number', 'minimum' => 0.25, 'maximum' => 5],
                            'kcal' => ['type' => 'integer', 'minimum' => 0, 'maximum' => 3000],
                            'protein_g' => ['type' => 'number', 'minimum' => 0, 'maximum' => 200],
                        ],
                        'required' => ['food', 'name', 'servings', 'kcal', 'protein_g'],
                    ],
                ],
            ],
            'required' => ['is_food', 'confidence', 'items'],
        ];
    }
}
