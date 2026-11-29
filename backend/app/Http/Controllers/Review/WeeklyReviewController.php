<?php

namespace App\Http\Controllers\Review;

use App\Http\Controllers\Controller;
use App\Models\WeeklyReview;
use App\Review\WeeklyNumbers;
use App\Review\WeeklyReviews;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** @group Weekly review */
class WeeklyReviewController extends Controller
{
    /**
     * Weekly review
     *
     * GET /weekly-review?week=2026-11-23 (any day in the week; default this week).
     */
    public function show(Request $request, WeeklyReviews $reviews): JsonResponse
    {
        $user = $request->user();
        $today = $user->localToday();
        $request->validate([
            'week' => ['nullable', 'date_format:Y-m-d', 'before_or_equal:'.$today->toDateString()],
            'fresh' => ['nullable', 'boolean'],
        ]);
        $day = $request->filled('week') ? CarbonImmutable::parse($request->input('week')) : $today;

        $review = $request->boolean('fresh')
            ? $reviews->get($user, $day, fresh: true)
            : $reviews->get($user, $day);

        return response()->json(['data' => $this->present($review, $today)]);
    }

    private function present(WeeklyReview $r, CarbonImmutable $today): array
    {
        $monday = $r->week_start;

        return [
            'week_start' => $monday->toDateString(),
            'previous_week' => $monday->subWeek()->toDateString(),
            'next_week' => $monday->addWeek()->lte(WeeklyNumbers::weekStart($today)) ? $monday->addWeek()->toDateString() : null,
            'numbers' => $r->numbers,
            'summary' => $r->summary,
            'summary_source' => $r->summary_source,
            'model' => $r->model,
            'generated_at' => $r->generated_at->toIso8601String(),
        ];
    }
}
