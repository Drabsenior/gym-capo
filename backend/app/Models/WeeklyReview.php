<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['week_start', 'numbers', 'summary', 'summary_source', 'model', 'rejected_reason', 'generated_at'])]
#[Hidden(['rejected_reason'])]
class WeeklyReview extends Model
{
    protected function casts(): array
    {
        return [
            'week_start' => 'immutable_date',
            'numbers' => 'array',
            'generated_at' => 'immutable_datetime',
        ];
    }

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
