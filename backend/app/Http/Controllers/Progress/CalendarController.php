<?php

namespace App\Http\Controllers\Progress;

use App\Http\Controllers\Controller;
use App\Models\DailySteps;
use App\Models\Milestone;
use App\Models\User;
use App\Models\WeighIn;
use App\Models\Workout;
use App\Services\TrainingCalendar;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Str;

/** @group Progress */
class CalendarController extends Controller
{
    /**
     * A month of activity
     *
     * GET /calendar?month=2026-11: everything that happened each day of the
     * month, grouped by the user's local date. Days with nothing are left out.
     */
    public function month(Request $request): JsonResponse
    {
        $request->validate(['month' => ['required', 'date_format:Y-m']]);
        $user = $request->user();
        $tz = $user->timezone;

        $start = CarbonImmutable::createFromFormat('!Y-m', $request->input('month'), $tz);
        $end = $start->endOfMonth();
        $days = [];
        $touch = function (string $date) use (&$days): void {
            $days[$date] ??= ['date' => $date, 'workouts' => [], 'weight_kg' => null, 'steps' => null, 'milestones' => []];
        };

        // A workout at 01:00 in Addis Ababa is 22:00 the day before in UTC,
        // so the month's edges are converted to UTC for the query and each
        // workout back to local time for its date.
        $workouts = $user->workouts()
            ->whereNotNull('finished_at')
            ->whereBetween('started_at', [$start->utc(), $end->utc()])
            ->with('workoutExercises.sets')
            ->orderBy('started_at')
            ->get();
        foreach ($workouts as $w) {
            /** @var Workout $w */
            $date = $w->started_at->copy()->setTimezone($tz)->toDateString();
            $touch($date);
            $summary = $w->summary();
            $days[$date]['workouts'][] = [
                'id' => $w->id,
                'name' => $w->name,
                'started_at' => $w->started_at,
                'duration_seconds' => $summary['duration_seconds'],
                'sets' => $summary['sets'],
                'volume_kg' => $summary['volume_kg'],
            ];
        }

        $range = [$start->toDateString(), $end->toDateString()];
        $user->weighIns()->whereBetween('date', $range)->get()->each(function (WeighIn $w) use (&$days, $touch) {
            $date = $w->date->toDateString();
            $touch($date);
            $days[$date]['weight_kg'] = $w->weight_kg;
        });
        $user->dailySteps()->whereBetween('date', $range)->get()->each(function (DailySteps $s) use (&$days, $touch) {
            $date = $s->date->toDateString();
            $touch($date);
            $days[$date]['steps'] = $s->steps;
        });
        $user->milestones()->with('exercise')
            ->whereBetween('achieved_at', [$start->utc(), $end->utc()])
            ->get()
            ->each(function (Milestone $m) use (&$days, $touch, $tz) {
                $date = $m->achieved_at->copy()->setTimezone($tz)->toDateString();
                $touch($date);
                $days[$date]['milestones'][] = ['id' => $m->id, 'title' => $m->title()];
            });

        ksort($days);

        return response()->json([
            'data' => [
                'month' => $start->format('Y-m'),
                'training_days' => $user->profile?->training_days ?? [],
                'step_goal' => $user->profile?->daily_step_goal,
                'days' => array_values($days),
            ],
        ]);
    }

    /**
     * Calendar subscription link
     *
     * The secret address the phone's calendar subscribes to. Calendar apps
     * can't send a login token, so the address itself is the key, like the
     * "secret address in iCal format" Google Calendar gives out.
     */
    public function link(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user->calendar_token === null) {
            $this->newToken($user);
        }

        return $this->linkResponse($user);
    }

    /**
     * New calendar link
     *
     * A new address: the old one stops working at once (if it leaked, say).
     */
    public function resetLink(Request $request): JsonResponse
    {
        $user = $request->user();
        $this->newToken($user);

        return $this->linkResponse($user);
    }

    /**
     * Calendar feed (iCal)
     *
     * @unauthenticated
     */
    public function feed(string $token, TrainingCalendar $calendar): Response
    {
        $user = User::where('calendar_token', $token)->with('profile')->firstOrFail();

        return response($calendar->ics($user), 200, [
            'Content-Type' => 'text/calendar; charset=utf-8',
            'Content-Disposition' => 'inline; filename="gym-capo.ics"',
        ]);
    }

    private function newToken(User $user): void
    {
        $user->forceFill(['calendar_token' => Str::random(40)])->save();
    }

    private function linkResponse(User $user): JsonResponse
    {
        $url = route('calendar.feed', ['token' => $user->calendar_token]);

        return response()->json(['data' => [
            'url' => $url,
            // webcal:// tells the phone "subscribe to this", not "download it".
            'webcal_url' => preg_replace('#^https?://#', 'webcal://', $url),
        ]]);
    }
}
