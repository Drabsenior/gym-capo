<?php

namespace App\Support;

/**
 * Principle 1 as a check: every number in a piece of AI text must appear in
 * the data it was given (or in the user's own words). Used by the evals
 * and, for the weekly review, before the text is shown at all.
 */
class Grounding
{
    /**
     * Numbers in $text found in none of the sources.
     *
     * @param  array<mixed>  $data  tool results or review numbers, any depth
     * @return list<string>
     */
    public function ungrounded(string $text, array $data, string $alsoAllowed = ''): array
    {
        $allowed = $this->numbersIn($alsoAllowed);
        array_walk_recursive($data, function ($value) use (&$allowed) {
            if (is_int($value) || is_float($value)) {
                $allowed[] = (float) $value;
            } elseif (is_string($value)) {
                array_push($allowed, ...$this->numbersIn($value));
            }
        });

        // "7-day average", "3-week streak": labels, not claims about the user.
        $text = preg_replace('/\b\d+-(day|week|month)s?\b/i', '', $text);

        $missing = [];
        foreach ($this->numbersIn($text) as $n) {
            $found = false;
            foreach ($allowed as $a) {
                if (abs(abs($a) - $n) < 0.051) {
                    $found = true;
                    break;
                }
            }
            if (! $found) {
                $missing[] = rtrim(rtrim(number_format($n, 2, '.', ''), '0'), '.');
            }
        }

        return array_values(array_unique($missing));
    }

    /** @return list<float> */
    public function numbersIn(string $text): array
    {
        preg_match_all('/\d[\d,]*(?:\.\d+)?/', $text, $m);

        return array_map(fn ($s) => (float) str_replace(',', '', $s), $m[0]);
    }
}
