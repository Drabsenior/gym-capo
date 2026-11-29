<?php

namespace App\Policies;

use App\Models\TrainerClient;
use App\Models\User;
use Illuminate\Auth\Access\Response;

class TrainerClientPolicy
{
    /** Read the chat: either side, even after it ended. */
    public function chat(User $user, TrainerClient $link): Response
    {
        return $link->includes($user) ? Response::allow() : Response::denyAsNotFound();
    }

    /** See what the client shares: their trainer, only while coaching lasts. */
    public function coach(User $user, TrainerClient $link): Response
    {
        return $link->trainer_id === $user->id && $link->isActive()
            ? Response::allow()
            : Response::denyAsNotFound();
    }
}
