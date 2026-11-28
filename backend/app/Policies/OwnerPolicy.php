<?php

namespace App\Policies;

use App\Models\User;
use Illuminate\Auth\Access\Response;
use Illuminate\Database\Eloquent\Model;

/**
 * The rule for anything that belongs to one user: yours, or a 404 (so ids
 * can't be probed to learn what exists).
 */
abstract class OwnerPolicy
{
    public function own(User $user, Model $model): Response
    {
        return $model->getAttribute('user_id') === $user->id
            ? Response::allow()
            : Response::denyAsNotFound();
    }
}
