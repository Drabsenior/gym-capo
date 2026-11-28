<?php

namespace App\Policies;

use App\Models\Milestone;
use App\Models\User;
use Illuminate\Auth\Access\Response;

/** Same rule as workouts: yours, or a 404. */
class MilestonePolicy
{
    public function own(User $user, Milestone $milestone): Response
    {
        return $milestone->user_id === $user->id
            ? Response::allow()
            : Response::denyAsNotFound();
    }
}
