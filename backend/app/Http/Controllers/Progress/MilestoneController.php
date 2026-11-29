<?php

namespace App\Http\Controllers\Progress;

use App\Enums\MilestoneType;
use App\Http\Controllers\Controller;
use App\Http\Requests\Progress\StoreMilestoneRequest;
use App\Http\Resources\MilestoneResource;
use App\Models\Milestone;
use App\Services\MilestoneTracker;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\ValidationException;

/** @group Progress */
class MilestoneController extends Controller
{
    /**
     * Milestones
     *
     * Open milestones first (oldest first), then the ones reached (newest first).
     */
    public function index(Request $request, MilestoneTracker $tracker): AnonymousResourceCollection
    {
        $user = $request->user();
        $milestones = $user->milestones()
            ->with('exercise')
            ->orderByRaw('achieved_at IS NOT NULL')
            ->orderByDesc('achieved_at')
            ->orderBy('id')
            ->get();

        $tracker->attachProgress($user, $milestones->whereNull('achieved_at'));

        return MilestoneResource::collection($milestones);
    }

    /** Create a milestone */
    public function store(StoreMilestoneRequest $request, MilestoneTracker $tracker): JsonResponse
    {
        $user = $request->user();
        $type = $request->enum('type', MilestoneType::class);
        $exerciseId = $request->validated('exercise_id');
        $target = (float) $request->validated('target');
        $baseline = $tracker->currentValue($user, $type, $exerciseId);

        if ($type === MilestoneType::BodyWeight && abs($target - $baseline) < 0.5) {
            throw ValidationException::withMessages([
                'target' => "You're already there! Pick a weight you're working towards.",
            ]);
        }

        $milestone = $user->milestones()->create([
            'type' => $type,
            'exercise_id' => $exerciseId,
            'target' => $target,
            'baseline' => $baseline,
        ]);

        // A milestone that's already met fires straight away, which is a
        // nicer surprise than a 422.
        $achieved = $this->milestonesAchieved($user);

        $milestone->refresh()->load('exercise');
        $tracker->attachProgress($user, collect([$milestone]));

        return MilestoneResource::make($milestone)
            ->additional(['milestones_achieved' => $achieved])
            ->response()
            ->setStatusCode(201);
    }

    /** Delete a milestone */
    public function destroy(Milestone $milestone): Response
    {
        Gate::authorize('own', $milestone);
        $milestone->delete();

        return response()->noContent();
    }
}
