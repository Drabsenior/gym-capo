<?php

namespace App\Coach\Providers;

use App\Coach\Model\Message;
use App\Review\TemplateWriter;
use Carbon\CarbonImmutable;

/**
 * The fake model's writing. Every number comes straight from a tool result;
 * nothing is added up or worked out here.
 */
class FakeReplies
{
    public function __construct(private TemplateWriter $template) {}

    public function help(): string
    {
        return "I'm your coach 🏋️ (in practice mode until a real AI is plugged in). I can look at your lifts, your weight trend, your steps, your milestones and today's plan.\n\n"
            ."Try \"How's my bench progressing?\" or \"Am I on track with my weight?\"";
    }

    /** @param  list<Message>  $messages */
    public function answer(array $messages): string
    {
        $results = $messages[array_key_last($messages)]->toolResults();
        $calls = [];
        foreach (array_reverse($messages) as $m) {
            if ($m->role === 'assistant' && $m->toolUses() !== []) {
                foreach ($m->toolUses() as $use) {
                    $calls[$use->id] = $use->name;
                }
                break;
            }
        }

        $parts = [];
        foreach ($results as $result) {
            $name = $calls[$result->toolUseId] ?? null;
            $parts[] = $result->isError
                ? "I couldn't look that up just now."
                : match ($name) {
                    'get_exercise_progress' => $this->exercise($result->content),
                    'get_weight_trend' => $this->weight($result->content),
                    'get_steps_summary' => $this->steps($result->content),
                    'get_milestones' => $this->milestones($result->content),
                    'get_todays_plan' => $this->plan($result->content),
                    'get_recent_workouts' => $this->recent($result->content),
                    'get_profile' => $this->profile($result->content),
                    'get_food_log' => $this->food($result->content),
                    'get_weekly_review' => $this->template->write($result->content),
                    default => '',
                };
        }

        return implode("\n\n", array_filter($parts));
    }

    private function exercise(array $r): string
    {
        if (! $r['found']) {
            $logged = $r['logged_exercises'] ?? [];

            return "I can't find \"{$r['asked_for']}\" in your finished workouts yet. "
                .($logged === []
                    ? 'Log your first session and ask me again!'
                    : 'So far you\'ve logged: '.implode(', ', array_slice($logged, 0, 6)).'.');
        }
        if ($r['sessions'] === []) {
            return "You've added {$r['exercise']} but there are no working sets yet.";
        }

        $first = $r['first'];
        $latest = $r['latest'];
        $next = $r['next_time']
            ? ' Next session, aim for '.$this->n($r['next_time']['weight_kg']).' kg × '.$r['next_time']['reps'].'. '.$r['next_time']['reason']
            : '';

        if ($r['session_count'] === 1) {
            return "{$r['exercise']}: one session so far ({$this->date($first['date'])}), top set "
                .$this->set($first['top_set']).'.'.$next;
        }

        $change = $r['top_weight_change_kg'];
        $verb = match (true) {
            $change > 0 => 'going up 📈',
            $change < 0 => 'dipped a little 📉',
            default => 'holding steady',
        };
        $delta = match (true) {
            $change > 0 => ', up '.$this->n($change).' kg'
                .($r['top_weight_change_percent'] !== null ? ' ('.$this->n($r['top_weight_change_percent']).'%)' : ''),
            $change < 0 => ', down '.$this->n(abs($change)).' kg',
            default => '',
        };
        $feel = match ($latest['difficulty']) {
            'easy' => ' Last time felt easy, so there\'s room to push.',
            'very_hard' => ' Last time was a real fight, so no shame in easing off a touch.',
            default => '',
        };

        return "{$r['exercise']}: {$verb}. Over {$r['session_count']} sessions your top set went from "
            .$this->set($first['top_set'])." ({$this->date($first['date'])}) to "
            .$this->set($latest['top_set'])." ({$this->date($latest['date'])}){$delta}. "
            .'Best estimated one-rep max: '.$this->n($r['best_estimated_1rm_kg']).' kg.'
            .$feel.$next;
    }

    private function weight(array $r): string
    {
        $s = $r['summary'];
        if ($s['seven_day_average_kg'] === null) {
            return 'No weigh-ins yet, so there\'s no trend to read. Step on the scale a few mornings this week and ask me again.';
        }

        $out = 'Your trend weight is '.$this->n($s['seven_day_average_kg']).' kg, '.$this->amount($s['since_start'])
            .' since you started at '.$this->n($s['start_kg']).' kg.';
        if ($s['weekly_rate'] !== null && $s['weekly_rate']['kg'] != 0) {
            $out .= ' Lately you\'re '.$this->amount($s['weekly_rate']).' a week.';
        }
        $target = $s['target_kg'] === null ? null : $this->n($s['target_kg']);

        return $out.' '.match ($s['pace']) {
            'reached' => 'You\'ve reached your target! 🎉 Time to pick a new goal.',
            'too_fast' => 'That\'s faster than is good for keeping your muscle. Eat a little more, especially protein. 🐢',
            'on_track' => "That's on track for {$target} kg 🚀"
                .($s['projected_date'] ? ', around '.$this->date($s['projected_date'], true).' at this pace.' : '.'),
            'stalled' => 'That\'s basically flat. Plateaus are normal; give it two more weeks before changing anything. 🧘',
            'off_track' => "That's drifting away from {$target} kg. Worth a look at food and steps this week. 🧭",
            default => is_array($s['to_goal'])
                ? $this->n($s['to_goal']['kg'])." kg to go to {$target} kg. A few more weigh-ins and I can tell you the pace."
                : 'A few more weigh-ins and I can tell you the pace.',
        };
    }

    private function steps(array $r): string
    {
        $out = "Today you're at {$this->n($r['today'])} of {$this->n($r['goal'])} steps. "
            ."Over the last {$r['days']} days you averaged {$this->n($r['average'])} and hit your goal on {$r['days_hit_goal']} of them.";
        if ($r['streak'] > 0) {
            $out .= " You're on a {$r['streak']}-day streak 🔥";
        }
        if ($r['best'] !== null) {
            $out .= ' Best day: '.$this->n($r['best']['steps']).' on '.$this->date($r['best']['date']).'.';
        }

        return $out;
    }

    private function milestones(array $r): string
    {
        if ($r['open'] === [] && $r['achieved'] === []) {
            return 'No milestones yet. Set one on the Progress tab. Future you loves a party 🎉';
        }
        $lines = array_map(
            fn ($m) => "• {$m['title']}: {$m['percent']}% (now {$this->n($m['current'])})".($m['percent'] >= 90 ? ' so close! 🤏' : ''),
            $r['open'],
        );
        $out = $r['open'] === [] ? 'Every milestone is done! Time for new ones.' : "Here's where your milestones stand:\n".implode("\n", $lines);
        if ($r['achieved'] !== []) {
            $out .= "\n\nAlready on the trophy shelf 🏆: ".implode(', ', array_column($r['achieved'], 'title')).'.';
        }

        return $out;
    }

    private function plan(array $r): string
    {
        return match ($r['type']) {
            'no_profile' => 'Finish your profile first and I\'ll plan your days.',
            'done' => "You already trained today ({$r['workout']['name']}, {$this->n($r['workout']['volume_kg'])} kg lifted). Recover, eat well, sleep. 💤",
            'rest' => "Rest day today 😴 Muscles grow on these. You're at {$this->n($r['steps']['today'])} of {$this->n($r['steps']['goal'])} steps, so a walk would be a nice touch.",
            default => "Today is {$r['focus']} day 💪"
                .($r['focus_last_trained'] ? ' (last one was '.$this->date($r['focus_last_trained']).')' : '')
                .". Here's the plan:\n"
                .implode("\n", array_map(fn ($e) => "• {$e['name']}: {$e['sets']} × {$e['reps']}"
                    .($e['weight_kg'] !== null && $e['weight_kg'] > 0 ? ' at '.$this->n($e['weight_kg']).' kg' : ''), $r['exercises']))
                .($r['notes'] !== [] ? "\n\n".implode(' ', $r['notes']) : ''),
        };
    }

    private function recent(array $r): string
    {
        if ($r['count'] === 0) {
            return "No finished workouts in the last {$r['days']} days. Today's a great day to fix that 😉";
        }
        $lines = array_map(function ($w) {
            $tops = array_map(
                fn ($e) => $e['name'].($e['top_kg'] > 0 ? ' '.$this->n($e['top_kg']).' kg' : ''),
                array_slice($w['exercises'], 0, 3),
            );

            return "• {$this->date($w['date'])}, {$w['name']}: ".implode(', ', $tops);
        }, array_slice($r['workouts'], 0, 3));

        return "In the last {$r['days']} days you finished {$r['count']} workouts and lifted {$this->n($r['total_volume_kg'])} kg in total. Most recent:\n"
            .implode("\n", $lines);
    }

    private function profile(array $r): string
    {
        if (! $r['has_profile']) {
            return 'You haven\'t set up your profile yet.';
        }

        return "You're {$r['age']}, starting from {$this->n($r['start_weight_kg'])} kg"
            .($r['target_weight_kg'] !== null ? " and aiming for {$this->n($r['target_weight_kg'])} kg" : '')
            .', training on '.implode(', ', $r['training_days']).'.';
    }

    private function food(array $r): string
    {
        if ($r['targets'] === null) {
            return 'Set up your profile and I can work out your targets.';
        }
        $t = $r['totals'];
        $target = $r['targets'];
        if ($r['entries'] === []) {
            return "Nothing logged today yet. Your target is about {$this->n($target['kcal'])} kcal with {$target['protein_g']} g of protein. "
                .'Log your first meal on the Home screen and I\'ll keep count.';
        }

        $left = $r['remaining'];
        $out = "So far today: {$this->n($t['kcal'])} kcal and {$this->n($t['protein_g'])} g of protein, "
            ."against about {$this->n($target['kcal'])} kcal and {$target['protein_g']} g. ";
        $out .= $left['kcal'] >= 0
            ? "That leaves {$this->n($left['kcal'])} kcal"
            : 'You\'re '.$this->n(abs($left['kcal'])).' kcal over, no drama, tomorrow\'s a new day';
        $out .= $left['protein_g'] > 0
            ? " and {$this->n($left['protein_g'])} g of protein to go. 🍗"
            : ', and protein is done. 💪';
        if ($target['floored']) {
            $out .= ' (Your target sits at a safe minimum, not lower, on purpose.)';
        }

        return $out;
    }

    private function set(array $set): string
    {
        return $this->n($set['weight_kg']).' kg × '.$set['reps'];
    }

    /** 62.5 → "62.5", 60.0 → "60", 12000 → "12,000". */
    private function n(float|int $v): string
    {
        $s = number_format((float) $v, 1, '.', ',');

        return str_ends_with($s, '.0') ? substr($s, 0, -2) : $s;
    }

    /** -3.3 → "down 3.3 kg", 1.2 → "up 1.2 kg". */
    /** {kg: 1.7, direction: "down"} → "down 1.7 kg" */
    private function amount(array $a): string
    {
        return $a['direction'].' '.$this->n($a['kg']).' kg';
    }

    /** "2026-11-25" → "Wed 25 Nov" (or "9 January 2027" when it's a long way off). */
    private function date(string $iso, bool $long = false): string
    {
        $d = CarbonImmutable::parse($iso);

        return $long ? $d->format('j F Y') : $d->format('D j M');
    }
}
