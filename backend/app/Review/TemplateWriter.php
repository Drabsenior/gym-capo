<?php

namespace App\Review;

use Carbon\CarbonImmutable;

/**
 * The review in plain sentences built in code: used when no real model is
 * set up, and whenever the AI's version fails a check. Same numbers, less
 * charm.
 */
class TemplateWriter
{
    public function write(array $n): string
    {
        $t = $n['training'];
        $lines = [];

        $lines[] = match (true) {
            $t['workouts'] === 0 => 'No workouts logged this week. Rest weeks happen; the gym will still be there.',
            $t['planned_per_week'] > 0 && $t['workouts'] >= $t['planned_per_week'] => "{$t['workouts']} of {$t['planned_per_week']} planned workouts done. Consistency: chef's kiss. 👨‍🍳",
            $t['planned_per_week'] > 0 => "{$t['workouts']} of {$t['planned_per_week']} planned workouts done.",
            default => "{$t['workouts']} workouts done.",
        };
        if ($t['workouts'] > 0) {
            $top = $t['by_muscle'][0] ?? null;
            $lines[] = "{$t['sets']} working sets, ".$this->n($t['volume_kg']).' kg moved in total'
                .($top ? ", most of it for {$top['muscle']} ({$top['sets']} sets)." : '.');
        }
        foreach (array_slice($t['personal_records'], 0, 2) as $pr) {
            $lines[] = "New best on {$pr['exercise']}: an estimated max of ".$this->n($pr['estimated_1rm_kg']).' kg, up from '.$this->n($pr['previous_best_kg']).' kg. 🏆';
        }

        $w = $n['weight'];
        if ($w['average_kg'] !== null) {
            $line = 'Weight averaged '.$this->n($w['average_kg']).' kg';
            if ($w['change_from_previous_week'] !== null) {
                $c = $w['change_from_previous_week'];
                $line .= $c['direction'] === 'no change' ? ', the same as last week' : ", {$c['direction']} ".$this->n($c['kg']).' kg on last week';
            }
            if (is_array($w['to_goal']) && $w['target_kg'] !== null) {
                $line .= ', with '.$this->n($w['to_goal']['kg'])." kg {$w['to_goal']['direction']} to reach ".$this->n($w['target_kg']).' kg';
            } elseif ($w['to_goal'] === 'reached') {
                $line .= ', and you\'ve reached your target 🎉';
            }
            $lines[] = $line.'.';
        }

        $f = $n['food'];
        if ($f['average_below_safe_minimum']) {
            $lines[] = 'Food averaged '.$this->n($f['average_kcal']).' kcal a day, below the safe minimum for you. Eating this little costs muscle and energy; aim for at least '.$this->n($f['target_kcal']).' kcal.';
        } elseif ($f['days_logged'] > 0) {
            $lines[] = "Food logged on {$f['days_logged']} days: ".$this->n($f['average_kcal']).' kcal and '.$f['average_protein_g'].' g protein a day on average'
                .($f['target_kcal'] ? ' (targets '.$this->n($f['target_kcal']).' kcal, '.$f['target_protein_g'].' g).' : '.');
        }

        $s = $n['steps'];
        if ($s['daily_average'] !== null) {
            $lines[] = $this->n($s['daily_average'])." steps a day on average; goal hit on {$s['days_hit_goal']} days.";
        }

        foreach ($n['changes']['alongside'] as $c) {
            $w = $c['weight_since_start'];
            if ($w !== null) {
                $lines[] = "Since starting {$c['name']} on ".$this->date($c['since']).", your weight is {$w['direction']} ".$this->n($w['kg'])
                    .' kg. That happened alongside it; it doesn\'t show the one caused the other.';
            }
        }

        return implode(' ', $lines);
    }

    private function n(float|int|null $v): string
    {
        return $v === null ? '?' : rtrim(rtrim(number_format((float) $v, 1, '.', ','), '0'), '.');
    }

    private function date(string $iso): string
    {
        return CarbonImmutable::parse($iso)->format('j F');
    }
}
