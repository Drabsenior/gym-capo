<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/** A coaching relationship: one trainer, one client, and what the client shares. */
#[Fillable(['trainer_id', 'client_id', 'share_workouts', 'share_weight', 'share_food', 'ended_at'])]
class TrainerClient extends Model
{
    protected function casts(): array
    {
        return [
            'share_workouts' => 'boolean',
            'share_weight' => 'boolean',
            'share_food' => 'boolean',
            'ended_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<User, $this> */
    public function trainer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'trainer_id');
    }

    /** @return BelongsTo<User, $this> */
    public function client(): BelongsTo
    {
        return $this->belongsTo(User::class, 'client_id');
    }

    /** @return HasMany<TrainerMessage, $this> */
    public function messages(): HasMany
    {
        return $this->hasMany(TrainerMessage::class);
    }

    /** @param Builder<TrainerClient> $query */
    public function scopeActive(Builder $query): void
    {
        $query->whereNull('ended_at');
    }

    public function isActive(): bool
    {
        return $this->ended_at === null;
    }

    public function includes(User $user): bool
    {
        return $user->id === $this->trainer_id || $user->id === $this->client_id;
    }

    public function otherThan(User $user): User
    {
        return $user->id === $this->trainer_id ? $this->client : $this->trainer;
    }

    /** @return array{workouts: bool, weight: bool, food: bool} */
    public function sharing(): array
    {
        return [
            'workouts' => $this->share_workouts,
            'weight' => $this->share_weight,
            'food' => $this->share_food,
        ];
    }

    public function unreadFor(User $user): int
    {
        return $this->messages()->where('sender_id', '!=', $user->id)->whereNull('read_at')->count();
    }
}
