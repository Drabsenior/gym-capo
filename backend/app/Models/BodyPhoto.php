<?php

namespace App\Models;

use App\Enums\Pose;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['taken_on', 'pose', 'path', 'width', 'height'])]
#[Hidden(['path'])]
class BodyPhoto extends Model
{
    protected function casts(): array
    {
        return [
            'taken_on' => 'immutable_date',
            'pose' => Pose::class,
        ];
    }

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
