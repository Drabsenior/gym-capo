<?php

namespace App\Models;

use App\Enums\TrackerSource;
use Database\Factories\WeighInFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['date', 'weight_kg', 'source'])]
class WeighIn extends Model
{
    /** @use HasFactory<WeighInFactory> */
    use HasFactory;

    protected function casts(): array
    {
        return [
            'date' => 'immutable_date',
            'weight_kg' => 'float',
            'source' => TrackerSource::class,
        ];
    }

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
