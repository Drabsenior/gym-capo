<?php

namespace App\Review;

use App\Models\User;
use App\Models\WeeklyReview;
use Carbon\CarbonImmutable;

/**
 * Fetches a week's review, building it when needed. A finished week is
 * written once; the current week is rebuilt at most every few hours, so
 * opening the screen doesn't cost an AI call each time.
 */
class WeeklyReviews
{
    public const REFRESH_HOURS = 3;

    public function __construct(
        private readonly WeeklyNumbers $numbers,
        private readonly ReviewWriter $writer,
    ) {}

    public function get(User $user, CarbonImmutable $anyDay, bool $fresh = false): WeeklyReview
    {
        $monday = WeeklyNumbers::weekStart($anyDay);
        $existing = $user->weeklyReviews()->where('week_start', $monday->toDateString())->first();

        if ($existing !== null && ! $fresh && $this->stillGood($existing, $user)) {
            return $existing;
        }

        $numbers = $this->numbers->for($user, $monday);
        $written = $this->writer->write($numbers, strtok((string) $user->name, ' ') ?: 'the user');

        return $user->weeklyReviews()->updateOrCreate(
            ['week_start' => $monday->toDateString()],
            [
                'numbers' => $numbers,
                'summary' => $written['text'],
                'summary_source' => $written['source'],
                'model' => $written['model'],
                'rejected_reason' => $written['rejected'],
                'generated_at' => now(),
            ],
        );
    }

    private function stillGood(WeeklyReview $review, User $user): bool
    {
        $weekEnd = CarbonImmutable::parse($review->week_start->addDays(7)->toDateString(), $user->timezone);

        // Written after the week ended: final. Otherwise: fresh enough?
        return $review->generated_at->gte($weekEnd)
            || $review->generated_at->gt(now()->subHours(self::REFRESH_HOURS));
    }
}
