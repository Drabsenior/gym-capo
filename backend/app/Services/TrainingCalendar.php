<?php

namespace App\Services;

use App\Models\User;
use App\Models\Workout;
use Carbon\CarbonImmutable;
use Carbon\CarbonInterface;

/**
 * Writes the user's training as an iCalendar (.ics) feed that the phone's
 * calendar app subscribes to and refreshes on its own: a weekly "Gym day"
 * on each planned training day, plus every finished workout.
 *
 * The format is plain text (RFC 5545), so it's built by hand rather than
 * with a library.
 */
class TrainingCalendar
{
    private const BYDAY = [1 => 'MO', 2 => 'TU', 3 => 'WE', 4 => 'TH', 5 => 'FR', 6 => 'SA', 7 => 'SU'];

    /** How far back finished workouts are included. */
    public const HISTORY_DAYS = 180;

    public function ics(User $user): string
    {
        $host = parse_url(config('app.url'), PHP_URL_HOST) ?: 'gymcapo.app';
        $stamp = $this->utc(now());

        $lines = [
            'BEGIN:VCALENDAR',
            'VERSION:2.0',
            'PRODID:-//Gym Capo//Training calendar//EN',
            'CALSCALE:GREGORIAN',
            'METHOD:PUBLISH',
            'X-WR-CALNAME:Gym Capo 💪',
            'X-WR-TIMEZONE:'.$user->timezone,
            // Ask calendar apps to check for new workouts every few hours.
            'REFRESH-INTERVAL;VALUE=DURATION:PT4H',
            'X-PUBLISHED-TTL:PT4H',
        ];

        $profile = $user->profile;
        if ($profile && $profile->training_days !== []) {
            $first = $this->firstTrainingDay($profile->created_at->toImmutable()->setTimezone($user->timezone), $profile->training_days);
            $byDay = implode(',', array_map(fn (int $d) => self::BYDAY[$d], $profile->training_days));

            array_push($lines,
                'BEGIN:VEVENT',
                "UID:gym-days-{$user->id}@{$host}",
                "DTSTAMP:{$stamp}",
                // All-day events carry no time, so no timezone can shift them.
                'DTSTART;VALUE=DATE:'.$first->format('Ymd'),
                'DTEND;VALUE=DATE:'.$first->addDay()->format('Ymd'),
                "RRULE:FREQ=WEEKLY;BYDAY={$byDay}",
                'SUMMARY:'.$this->text('💪 Gym day'),
                'DESCRIPTION:'.$this->text('Planned in Gym Capo. Change your training days in the app.'),
                'TRANSP:TRANSPARENT', // don't show as busy
                'END:VEVENT',
            );
        }

        $workouts = $user->workouts()
            ->whereNotNull('finished_at')
            ->where('started_at', '>=', now()->subDays(self::HISTORY_DAYS))
            ->with('workoutExercises.exercise', 'workoutExercises.sets')
            ->orderBy('started_at')
            ->get();

        foreach ($workouts as $workout) {
            array_push($lines,
                'BEGIN:VEVENT',
                "UID:workout-{$workout->id}@{$host}",
                "DTSTAMP:{$stamp}",
                'DTSTART:'.$this->utc($workout->started_at),
                'DTEND:'.$this->utc($workout->finished_at),
                'SUMMARY:'.$this->text('🏋️ '.($workout->name ?: 'Workout')),
                'DESCRIPTION:'.$this->text($this->describe($workout)),
                'END:VEVENT',
            );
        }

        $lines[] = 'END:VCALENDAR';

        return implode("\r\n", array_map($this->fold(...), $lines))."\r\n";
    }

    /** The first planned training day on or after the profile was made. */
    private function firstTrainingDay(CarbonImmutable $from, array $days): CarbonImmutable
    {
        $day = $from->startOfDay();
        while (! in_array($day->isoWeekday(), $days, true)) {
            $day = $day->addDay();
        }

        return $day;
    }

    private function describe(Workout $workout): string
    {
        $summary = $workout->summary();
        $lines = $workout->workoutExercises->map(function ($entry) {
            $working = $entry->sets->where('is_warmup', false);
            $top = $working->max('weight_kg');

            return '• '.$entry->exercise->name.': '.$working->count().' sets'.($top > 0 ? ', top '.(float) $top.' kg' : '');
        });

        return $lines->push('', 'Volume: '.number_format($summary['volume_kg']).' kg')->implode("\n");
    }

    private function utc(CarbonInterface $time): string
    {
        return $time->copy()->utc()->format('Ymd\THis\Z');
    }

    /** Text values escape backslashes, commas, semicolons and newlines. */
    private function text(string $value): string
    {
        return str_replace(['\\', ';', ',', "\n"], ['\\\\', '\;', '\,', '\n'], $value);
    }

    /**
     * Lines over 75 bytes are split, each continuation starting with a space.
     * Never splits inside a multi-byte character such as an emoji.
     */
    private function fold(string $line): string
    {
        $out = [];
        while (strlen($line) > 75) {
            $cut = 75;
            while ($cut > 0 && (ord($line[$cut]) & 0xC0) === 0x80) {
                $cut--; // step back off a UTF-8 continuation byte
            }
            $out[] = substr($line, 0, $cut);
            $line = ' '.substr($line, $cut);
        }
        $out[] = $line;

        return implode("\r\n", $out);
    }
}
