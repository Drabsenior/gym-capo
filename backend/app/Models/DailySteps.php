<?php

namespace App\Models;

use App\Enums\TrackerSource;
use Database\Factories\DailyStepsFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['date', 'steps', 'source'])]
class DailySteps extends Model
{
    /** @use HasFactory<DailyStepsFactory> */
    use HasFactory;

    protected $table = 'daily_steps';

    protected function casts(): array
    {
        return [
            'date' => 'immutable_date',
            'steps' => 'integer',
            'source' => TrackerSource::class,
        ];
    }

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
