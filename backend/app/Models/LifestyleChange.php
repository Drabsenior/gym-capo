<?php

namespace App\Models;

use App\Enums\ChangeKind;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['kind', 'name', 'dose', 'started_on', 'stopped_on'])]
class LifestyleChange extends Model
{
    protected function casts(): array
    {
        return [
            'kind' => ChangeKind::class,
            'started_on' => 'immutable_date',
            'stopped_on' => 'immutable_date',
        ];
    }

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function isActive(): bool
    {
        return $this->stopped_on === null;
    }
}
