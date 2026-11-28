<?php

namespace App\Models;

use App\Enums\ExperienceLevel;
use App\Enums\Goal;
use App\Enums\Sex;
use Database\Factories\ProfileFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'sex',
    'birth_date',
    'height_cm',
    'start_weight_kg',
    'target_weight_kg',
    'goal',
    'experience',
    'training_days',
    'daily_step_goal',
])]
class Profile extends Model
{
    /** @use HasFactory<ProfileFactory> */
    use HasFactory;

    protected function casts(): array
    {
        return [
            'sex' => Sex::class,
            'goal' => Goal::class,
            'experience' => ExperienceLevel::class,
            'birth_date' => 'date',
            // decimal:1 returns a string like "180.5" so no float rounding
            // creeps in between MySQL and JSON.
            'height_cm' => 'decimal:1',
            'start_weight_kg' => 'decimal:1',
            'target_weight_kg' => 'decimal:1',
            'training_days' => 'array',
            'daily_step_goal' => 'integer',
        ];
    }

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function age(): int
    {
        return (int) $this->birth_date->diffInYears(now());
    }
}
