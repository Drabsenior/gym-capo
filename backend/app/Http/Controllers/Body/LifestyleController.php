<?php

namespace App\Http\Controllers\Body;

use App\Enums\ChangeKind;
use App\Http\Controllers\Controller;
use App\Models\LifestyleChange;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;

/**
 * @group Food, body & lifestyle
 *
 * Supplements and diet changes, each with when it started and stopped.
 */
class LifestyleController extends Controller
{
    /** Supplements and diet changes */
    public function index(Request $request): JsonResponse
    {
        $changes = $request->user()->lifestyleChanges()
            ->orderByRaw('stopped_on IS NOT NULL')
            ->latest('started_on')
            ->get();

        return response()->json(['data' => $changes->map(fn ($c) => $this->present($c))]);
    }

    /** Add a supplement or diet change */
    public function store(Request $request): JsonResponse
    {
        $today = $request->user()->localToday()->toDateString();
        $data = $request->validate([
            'kind' => ['required', Rule::enum(ChangeKind::class)],
            'name' => ['required', 'string', 'max:60'],
            'dose' => ['nullable', 'string', 'max:40'],
            'started_on' => ['required', 'date_format:Y-m-d', "before_or_equal:{$today}"],
        ]);

        $change = $request->user()->lifestyleChanges()->create($data);

        return response()->json(['data' => $this->present($change)], 201);
    }

    /**
     * Update or stop a change
     *
     * Mostly for stopping: {"stopped_on": "2026-11-28"}.
     */
    public function update(Request $request, LifestyleChange $change): JsonResponse
    {
        Gate::authorize('own', $change);
        $today = $request->user()->localToday()->toDateString();
        $data = $request->validate([
            'name' => ['sometimes', 'string', 'max:60'],
            'dose' => ['sometimes', 'nullable', 'string', 'max:40'],
            'stopped_on' => [
                'sometimes', 'nullable', 'date_format:Y-m-d',
                'after_or_equal:'.$change->started_on->toDateString(), "before_or_equal:{$today}",
            ],
        ], ['stopped_on.after_or_equal' => "It can't stop before it started."]);

        $change->update($data);

        return response()->json(['data' => $this->present($change)]);
    }

    /** Delete a change */
    public function destroy(LifestyleChange $change): Response
    {
        Gate::authorize('own', $change);
        $change->delete();

        return response()->noContent();
    }

    /** @return array<string, mixed> */
    private function present(LifestyleChange $c): array
    {
        return [
            'id' => $c->id,
            'kind' => $c->kind,
            'name' => $c->name,
            'dose' => $c->dose,
            'started_on' => $c->started_on->toDateString(),
            'stopped_on' => $c->stopped_on?->toDateString(),
            'active' => $c->isActive(),
        ];
    }
}
