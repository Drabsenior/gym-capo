<?php

namespace App\Http\Controllers\Trainer;

use App\Enums\Role;
use App\Events\CoachingUpdated;
use App\Http\Controllers\Controller;
use App\Models\TrainerClient;
use App\Models\User;
use App\Trainer\Live;
use App\Trainer\TrainerCode;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * @group Trainer
 *
 * The member's side: find a trainer by code, connect, choose what to share, end it.
 */
class MyTrainerController extends Controller
{
    /** My trainer */
    public function show(Request $request): JsonResponse
    {
        $link = $request->user()->currentTrainerLink();

        return response()->json(['coaching' => $link ? self::present($link, $request->user()) : null]);
    }

    /**
     * Look up a trainer code
     *
     * "Connect with Selam?" before anything is saved.
     */
    public function lookup(Request $request): JsonResponse
    {
        $trainer = $this->trainerFor($request->validate(['code' => ['required', 'string', 'max:20']])['code']);

        return response()->json(['trainer' => ['id' => $trainer->id, 'name' => $trainer->name]]);
    }

    /** Connect with a trainer */
    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'code' => ['required', 'string', 'max:20'],
            'sharing' => ['present', 'array:workouts,weight,food'],
            'sharing.*' => ['boolean'],
        ]);
        $trainer = $this->trainerFor($data['code']);
        $user = $request->user();

        // Locking the user's row makes two quick taps on "Connect" queue up,
        // so the second one sees the first link and gets the 409.
        $link = DB::transaction(function () use ($user, $trainer, $data) {
            User::whereKey($user->id)->lockForUpdate()->first();
            if (TrainerClient::query()->active()->where('client_id', $user->id)->exists()) {
                return null;
            }

            return TrainerClient::create([
                'trainer_id' => $trainer->id,
                'client_id' => $user->id,
                'share_workouts' => (bool) ($data['sharing']['workouts'] ?? false),
                'share_weight' => (bool) ($data['sharing']['weight'] ?? false),
                'share_food' => (bool) ($data['sharing']['food'] ?? false),
            ]);
        });

        abort_if($link === null, 409, 'You already have a trainer. End that coaching first.');
        Live::send(new CoachingUpdated($link, CoachingUpdated::STARTED));

        return response()->json(['coaching' => self::present($link->load('trainer'), $user)], 201);
    }

    /** Change what the trainer sees */
    public function sharing(Request $request): JsonResponse
    {
        $data = $request->validate([
            'workouts' => ['sometimes', 'boolean'],
            'weight' => ['sometimes', 'boolean'],
            'food' => ['sometimes', 'boolean'],
        ]);
        $link = $request->user()->currentTrainerLink() ?? abort(404, 'You don\'t have a trainer.');

        $link->update(collect($data)->mapWithKeys(fn ($on, $what) => ["share_{$what}" => $on])->all());
        Live::send(new CoachingUpdated($link, CoachingUpdated::SHARING));

        return response()->json(['coaching' => self::present($link, $request->user())]);
    }

    /**
     * End coaching
     *
     * Ends it now: the trainer loses access to shared data straight away.
     */
    public function destroy(Request $request): Response
    {
        $link = $request->user()->currentTrainerLink() ?? abort(404, 'You don\'t have a trainer.');

        $link->update(['ended_at' => now()]);
        Live::send(new CoachingUpdated($link, CoachingUpdated::ENDED));

        return response()->noContent();
    }

    private function trainerFor(string $code): User
    {
        $normal = TrainerCode::normalize($code);
        $trainer = $normal === null ? null : User::where('trainer_code', $normal)->where('role', Role::Trainer)->first();

        return $trainer ?? throw ValidationException::withMessages([
            'code' => 'No trainer has that code. Check it with them, letter by letter.',
        ]);
    }

    /** @return array<string, mixed> */
    public static function present(TrainerClient $link, User $viewer): array
    {
        return [
            'id' => $link->id,
            'trainer' => ['id' => $link->trainer->id, 'name' => $link->trainer->name],
            'sharing' => $link->sharing(),
            'connected_at' => $link->created_at->toIso8601String(),
            'unread' => $link->unreadFor($viewer),
        ];
    }
}
