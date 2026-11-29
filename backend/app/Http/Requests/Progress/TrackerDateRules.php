<?php

namespace App\Http\Requests\Progress;

use Carbon\CarbonImmutable;

/**
 * A tracker date is a calendar day in the user's own timezone: not in the
 * future, and not older than two years.
 */
trait TrackerDateRules
{
    /** @return list<string> */
    protected function dateRules(): array
    {
        // No user when tools (like the API docs generator) read the rules.
        $today = $this->user()?->localToday() ?? CarbonImmutable::today();

        return [
            'required',
            'date_format:Y-m-d',
            'before_or_equal:'.$today->toDateString(),
            'after_or_equal:'.$today->subYears(2)->toDateString(),
        ];
    }

    /** @return array<string, string> */
    protected function dateMessages(string $field): array
    {
        return [
            "{$field}.before_or_equal" => "That day hasn't happened yet. Nice optimism though.",
            "{$field}.after_or_equal" => 'That is more than two years ago.',
        ];
    }
}
