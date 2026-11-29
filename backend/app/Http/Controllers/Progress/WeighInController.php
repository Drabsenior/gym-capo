<?php

namespace App\Http\Controllers\Progress;

use App\Enums\TrackerSource;
use App\Http\Controllers\Controller;
use App\Http\Requests\Progress\LogWeighInRequest;
use App\Http\Requests\Progress\SyncWeighInsRequest;
use App\Services\HealthImport;
use App\Services\WeightTrend;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

/** @group Progress */
class WeighInController extends Controller
{
    /**
     * Weight history and trend
     *
     * Weigh-ins for the chart (with the trend line) and the numbers under it.
     */
    public function index(Request $request, WeightTrend $trend): JsonResponse
    {
        $days = $request->validate(['days' => ['sometimes', 'integer', 'between:7,730']])['days'] ?? 90;
        $user = $request->user();
        $today = $user->localToday();
        $from = $today->subDays($days - 1);

        // Read a little before the chart starts, so its first trend points
        // average a full week and the weekly rate always sees four weeks.
        $lookback = min(
            $from->subDays(WeightTrend::AVERAGE_DAYS - 1),
            $today->subDays(WeightTrend::RATE_DAYS),
        );
        $entries = $user->weighIns()
            ->where('date', '>=', $lookback->toDateString())
            ->orderBy('date')
            ->get();

        $points = $trend->points($entries);
        $profile = $user->profile;

        return response()->json([
            'data' => array_values(array_filter($points, fn ($p) => $p['date'] >= $from->toDateString())),
            'summary' => $trend->summary(
                $points,
                (float) $profile?->start_weight_kg,
                $profile?->target_weight_kg === null ? null : (float) $profile->target_weight_kg,
                $today,
            ),
        ]);
    }

    /**
     * Log a weigh-in
     *
     * PUT /weigh-ins/{date}: one weight per day, so logging twice replaces it.
     */
    public function upsert(LogWeighInRequest $request): JsonResponse
    {
        $user = $request->user();
        $entry = $user->weighIns()->updateOrCreate(
            ['date' => $request->validated('date')],
            ['weight_kg' => $request->validated('weight_kg'), 'source' => TrackerSource::Manual],
        );

        return response()->json([
            'data' => [
                'date' => $entry->date->toDateString(),
                'weight_kg' => (float) $entry->weight_kg,
                'source' => $entry->source,
            ],
            'milestones_achieved' => $this->milestonesAchieved($user),
        ], $entry->wasRecentlyCreated ? 201 : 200);
    }

    /** Delete a weigh-in */
    public function destroy(Request $request, string $date): Response
    {
        $request->user()->weighIns()->where('date', $date)->delete();

        return response()->noContent();
    }

    /** Sync weigh-ins from the phone */
    public function sync(SyncWeighInsRequest $request, HealthImport $import): JsonResponse
    {
        $user = $request->user();
        $result = $import->import($user->weighIns(), 'weight_kg', $request->validated('entries'));

        return response()->json([
            ...$result,
            'milestones_achieved' => $this->milestonesAchieved($user),
        ]);
    }
}
