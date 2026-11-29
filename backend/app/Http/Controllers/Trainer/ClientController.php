<?php

namespace App\Http\Controllers\Trainer;

use App\Coach\Tools\GetWeightTrend;
use App\Http\Controllers\Controller;
use App\Models\TrainerClient;
use App\Models\TrainerMessage;
use App\Models\User;
use App\Models\Workout;
use App\Models\WorkoutExercise;
use App\Review\WeeklyNumbers;
use App\Trainer\TrainerCode;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

/**
 * @group Trainer
 *
 * The trainer's side: their clients, and what each one chose to share.
 */
class ClientController extends Controller
{
    /** My clients (trainers) */
    public function index(Request $request): JsonResponse
    {
        $trainer = $request->user();
        $links = $trainer->coaching()->active()
            ->with(['client', 'messages' => fn ($q) => $q->latest('id')->limit(1)])
            ->get()
            ->map(fn (TrainerClient $link) => [
                'id' => $link->id,
                'client' => ['id' => $link->client->id, 'name' => $link->client->name],
                'sharing' => $link->sharing(),
                'connected_at' => $link->created_at->toIso8601String(),
                'unread' => $link->unreadFor($trainer),
                'last_message' => ($m = $link->messages->first()) instanceof TrainerMessage ? [
                    'body' => $m->body,
                    'from_me' => $m->sender_id === $trainer->id,
                    'sent_at' => $m->created_at->toIso8601String(),
                ] : null,
            ])
            // Newest conversation first; a client who never wrote sorts by when they joined.
            ->sortByDesc(fn ($c) => $c['last_message']['sent_at'] ?? $c['connected_at'])
            ->values();

        return response()->json(['code' => $trainer->trainer_code, 'clients' => $links]);
    }

    /**
     * A client's shared numbers
     *
     * This week's numbers, computed in code, with only the parts the client
     * switched on. Supplements, diet changes and body photos are never here.
     */
    public function progress(TrainerClient $link, WeeklyNumbers $numbers, GetWeightTrend $trend): JsonResponse
    {
        Gate::authorize('coach', $link);
        $client = $link->client;
        $week = $numbers->for($client, WeeklyNumbers::weekStart($client->localToday()));

        return response()->json(array_filter([
            'client' => ['id' => $client->id, 'name' => $client->name],
            'sharing' => $link->sharing(),
            'week' => $week['week'],
            'training' => $link->share_workouts ? $week['training'] : null,
            'steps' => $link->share_workouts ? $week['steps'] : null,
            'recent_workouts' => $link->share_workouts ? $this->recentWorkouts($client) : null,
            'goal' => $link->share_weight ? $client->profile?->goal?->value : null,
            'weight' => $link->share_weight ? $week['weight'] : null,
            'weight_trend' => $link->share_weight ? $trend->run($client, [])['summary'] : null,
            'food' => $link->share_food ? $week['food'] : null,
        ], fn ($v) => $v !== null));
    }

    /**
     * New trainer code
     *
     * A new code; clients already connected stay connected.
     */
    public function resetCode(Request $request): JsonResponse
    {
        $request->user()->forceFill(['trainer_code' => TrainerCode::generate()])->save();

        return response()->json(['code' => $request->user()->trainer_code]);
    }

    /** @return list<array<string, mixed>> */
    private function recentWorkouts(User $client): array
    {
        return $client->workouts()->whereNotNull('finished_at')->latest('started_at')->limit(5)
            ->with(['workoutExercises.exercise', 'workoutExercises.sets'])
            ->get()
            ->map(fn (Workout $w) => [
                'id' => $w->id,
                'name' => $w->name,
                'date' => $w->started_at->copy()->setTimezone($client->timezone)->toDateString(),
                'minutes' => (int) round($w->started_at->diffInMinutes($w->finished_at)),
                'exercises' => $w->workoutExercises->map(function (WorkoutExercise $e) {
                    $working = $e->sets->where('is_warmup', false);
                    $top = $working->sortBy([['weight_kg', 'desc'], ['reps', 'desc']])->first();

                    return [
                        'name' => $e->exercise->name,
                        'sets' => $working->count(),
                        'top_set' => $top ? ['weight_kg' => (float) $top->weight_kg, 'reps' => $top->reps] : null,
                        'difficulty' => $e->difficulty?->value,
                    ];
                })->filter(fn ($e) => $e['sets'] > 0)->values()->all(),
            ])->all();
    }
}
