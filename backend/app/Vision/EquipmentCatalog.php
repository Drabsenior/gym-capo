<?php

namespace App\Vision;

use App\Models\Exercise;
use Illuminate\Support\Collection;

/** The machines in database/data/equipment.php, with their library exercises. */
class EquipmentCatalog
{
    /** @var array<string, array<string, mixed>> */
    private array $items;

    public function __construct()
    {
        $this->items = require database_path('data/equipment.php');
    }

    /** @return list<string> */
    public function keys(): array
    {
        return array_keys($this->items);
    }

    public function has(string $key): bool
    {
        return isset($this->items[$key]);
    }

    /** @return list<array{key: string, name: string, emoji: string, kind: string}> */
    public function list(): array
    {
        return array_map(fn (string $key) => $this->brief($key), $this->keys());
    }

    /** @return array{key: string, name: string, emoji: string, kind: string} */
    public function brief(string $key): array
    {
        $item = $this->items[$key];

        return ['key' => $key, 'name' => $item['name'], 'emoji' => $item['emoji'], 'kind' => $item['kind']];
    }

    /** Everything the app shows for one machine. */
    public function detail(string $key): array
    {
        $item = $this->items[$key];

        return [
            ...$this->brief($key),
            'muscles' => $item['muscles'],
            'steps' => $item['steps'],
            'tips' => $item['tips'],
            'exercises' => $this->exercises($item['exercises']),
        ];
    }

    /**
     * Library exercises by exact name, in the catalog's order; names the
     * library doesn't have are skipped.
     *
     * @param  list<string>  $names
     * @return Collection<int, array{id: int, name: string, category: string, image_url: ?string}>
     */
    private function exercises(array $names): Collection
    {
        $found = Exercise::whereIn('name', $names)->get(['id', 'name', 'category', 'image_url'])->keyBy('name');

        return collect($names)
            ->filter(fn (string $name) => $found->has($name))
            ->map(fn (string $name) => $found[$name]->only(['id', 'name', 'category', 'image_url']))
            ->values();
    }
}
