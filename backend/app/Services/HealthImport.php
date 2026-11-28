<?php

namespace App\Services;

use App\Enums\TrackerSource;
use App\Models\User;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * Saves daily values read from the phone's health app.
 *
 * Runs again and again (every time the app opens), so it upserts: a day
 * already synced is updated, not duplicated. A value the user typed in
 * themselves always wins over the health app's.
 */
class HealthImport
{
    /**
     * @param  HasMany<*, User>  $relation  e.g. $user->weighIns()
     * @param  list<array{date: string, value: int|float}>  $entries
     * @return array{synced: int, kept_manual: int}
     */
    public function import(HasMany $relation, string $column, array $entries): array
    {
        $dates = array_column($entries, 'date');
        $manual = (clone $relation)
            ->where('source', TrackerSource::Manual)
            ->whereIn('date', $dates)
            ->toBase()
            ->pluck('date')
            ->map(fn ($d) => substr((string) $d, 0, 10))
            ->all();

        $userId = $relation->getParentKey();
        $rows = collect($entries)
            ->reject(fn ($e) => in_array($e['date'], $manual, true))
            ->map(fn ($e) => [
                'user_id' => $userId,
                'date' => $e['date'],
                $column => $e['value'],
                'source' => TrackerSource::Health->value,
            ])
            ->values()
            ->all();

        if ($rows !== []) {
            // One INSERT … ON DUPLICATE KEY UPDATE for the whole batch,
            // matched on the (user_id, date) unique index.
            $relation->getRelated()->newQuery()->upsert($rows, ['user_id', 'date'], [$column, 'source']);
        }

        return ['synced' => count($rows), 'kept_manual' => count($entries) - count($rows)];
    }
}
