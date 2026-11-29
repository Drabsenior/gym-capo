<?php

use App\Models\TrainerClient;
use App\Models\User;
use Illuminate\Support\Facades\Broadcast;

// Who may listen to which private channel. The app asks
// /api/broadcasting/auth before subscribing; Reverb only lets it in with
// the signature that endpoint returns.

// Your own inbox: new messages and clients, for list screens.
Broadcast::channel('users.{id}', fn (User $user, int $id) => $user->id === $id);

// One coaching chat: its two people, while it lasts.
Broadcast::channel('coaching.{link}', fn (User $user, TrainerClient $link) => $link->isActive() && $link->includes($user));
