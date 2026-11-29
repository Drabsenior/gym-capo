<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['sender_id', 'body', 'read_at'])]
class TrainerMessage extends Model
{
    protected function casts(): array
    {
        return [
            // Chats with a trainer talk about bodies and health: encrypted at
            // rest with the app key, like other health data.
            'body' => 'encrypted',
            'read_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<TrainerClient, $this> */
    public function trainerClient(): BelongsTo
    {
        return $this->belongsTo(TrainerClient::class);
    }

    /** @return array<string, mixed> */
    public function present(): array
    {
        return [
            'id' => $this->id,
            'body' => $this->body,
            'sender_id' => $this->sender_id,
            'sent_at' => $this->created_at->toIso8601String(),
            'read_at' => $this->read_at?->toIso8601String(),
        ];
    }
}
