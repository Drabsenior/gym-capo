<?php

namespace App\Http\Controllers\Progress;

use App\Enums\TrackerSource;
use App\Http\Controllers\Controller;
use App\Http\Requests\Progress\LogStepsRequest;
use App\Http\Requests\Progress\SyncStepsRequest;
use App\Http\Resources\ProfileResource;
use App\Models\DailySteps;
use App\Services\HealthImport;
use App\Services\StepStats;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** @group Progress */
class StepsController extends Controller
{
    /**
     * Steps history
     *
     * Every day in the range, oldest first. Days with no data have steps: null.
     */
    public function index(Request $request, StepStats $stats): JsonResponse
    {
        $days = $request->validate(['days' => ['sometimes', 'integer', 'between:7,365']])['days'] ?? 14;
        $user = $request->user();
        $today = $user->localToday();
        $from = $today->subDays($days - 1);

        $entries = $user->dailySteps()->where('date', '>=', $from->toDateString())->get();
        $byDate = $entries->keyBy(fn (DailySteps $d) => $d->date->toDateString());

        $series = [];
        for ($day = $from; $day->lte($today); $day = $day->addDay()) {
            $series[] = ['date' => $day->toDateString(), 'steps' => $byDate->get($day->toDateString())?->steps];
        }

        // The streak can run longer than the chart, so it reads its own history.
        $streakDays = $user->dailySteps()
            ->where('date', '>=', $today->subDays(365)->toDateString())
            ->get();
        $goal = $user->profile?->daily_step_goal ?? 8000;

        return response()->json([
            'data' => $series,
            'summary' => $stats->summary($entries, $goal, $today, $streakDays),
        ]);
    }

    /** Log steps for a day */
    public function upsert(LogStepsRequest $request): JsonResponse
    {
        $user = $request->user();
        $entry = $user->dailySteps()->updateOrCreate(
            ['date' => $request->validated('date')],
            ['steps' => $request->validated('steps'), 'source' => TrackerSource::Manual],
        );

        return response()->json([
            'data' => ['date' => $entry->date->toDateString(), 'steps' => $entry->steps, 'source' => $entry->source],
            'milestones_achieved' => $this->milestonesAchieved($user),
        ], $entry->wasRecentlyCreated ? 201 : 200);
    }

    /** Sync steps from the phone */
    public function sync(SyncStepsRequest $request, HealthImport $import): JsonResponse
    {
        $user = $request->user();
        $result = $import->import($user->dailySteps(), 'steps', $request->validated('entries'));

        return response()->json([
            ...$result,
            'milestones_achieved' => $this->milestonesAchieved($user),
        ]);
    }

    /** Set the step goal */
    public function goal(Request $request): ProfileResource
    {
        $data = $request->validate(['daily_step_goal' => ['required', 'integer', 'between:1000,50000']]);
        $profile = $request->user()->profile()->firstOrFail();
        $profile->update($data);

        return ProfileResource::make($profile);
    }
}
