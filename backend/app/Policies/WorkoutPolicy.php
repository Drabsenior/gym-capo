<?php

namespace App\Policies;

use App\Models\User;
use App\Models\Workout;
use Illuminate\Auth\Access\Response;

/**
 * Who may do what with a workout. Laravel finds this class by name
 * (Workout → WorkoutPolicy) and controllers ask it via Gate::authorize().
 */
class WorkoutPolicy
{
    /**
     * One rule covers view, update and delete: it must be yours. Someone
     * else's workout answers 404, not 403, so ids can't be probed to learn
     * that a workout exists.
     */
    public function own(User $user, Workout $workout): Response
    {
        return $workout->user_id === $user->id
            ? Response::allow()
            : Response::denyAsNotFound();
    }
}
