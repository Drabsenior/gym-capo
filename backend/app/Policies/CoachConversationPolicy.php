<?php

namespace App\Policies;

use App\Models\CoachConversation;
use App\Models\User;
use Illuminate\Auth\Access\Response;

/** Your conversations only; anyone else's is a 404. */
class CoachConversationPolicy
{
    public function own(User $user, CoachConversation $conversation): Response
    {
        return $conversation->user_id === $user->id
            ? Response::allow()
            : Response::denyAsNotFound();
    }
}
