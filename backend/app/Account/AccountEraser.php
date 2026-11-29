<?php

namespace App\Account;

use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

/**
 * Deletes a user and everything they own (Principle 3). The database
 * cascades from users to every table; two things don't cascade and are
 * removed here: Sanctum tokens (a polymorphic link) and the encrypted
 * photo files on disk.
 */
class AccountEraser
{
    public function erase(User $user): void
    {
        DB::transaction(function () use ($user) {
            $user->tokens()->delete();
            $user->delete();
        });
        // After the commit: a failed transaction must not lose the photos.
        Storage::disk('local')->deleteDirectory("body-photos/{$user->id}");
    }
}
