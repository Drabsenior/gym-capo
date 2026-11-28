<?php

namespace App\Models;

use App\Enums\MilestoneType;
use Database\Factories\MilestoneFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Str;

#[Fillable(['type', 'exercise_id', 'target', 'baseline', 'achieved_at'])]
class Milestone extends Model
{
    /** @use HasFactory<MilestoneFactory> */
    use HasFactory;

    /**
     * Filled in by MilestoneTracker, never saved:
     * ['current' => float, 'percent' => int, 'met' => bool].
     *
     * @var array{current: float, percent: int, met: bool}|null
     */
    public ?array $progress = null;

    protected function casts(): array
    {
        return [
            'type' => MilestoneType::class,
            'target' => 'float',
            'baseline' => 'float',
            'achieved_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    /** @return BelongsTo<Exercise, $this> */
    public function exercise(): BelongsTo
    {
        return $this->belongsTo(Exercise::class);
    }

    /** @param  Builder<Milestone>  $query */
    public function scopeOpen(Builder $query): void
    {
        $query->whereNull('achieved_at');
    }

    /** What the app shows, and what the notification says. */
    public function title(): string
    {
        $n = fn (float $v) => rtrim(rtrim(number_format($v, 1, '.', ','), '0'), '.');

        return match ($this->type) {
            MilestoneType::BodyWeight => 'Reach '.$n($this->target).' kg',
            MilestoneType::Lift => ($this->exercise?->name ?? 'Lift').' '.$n($this->target).' kg',
            MilestoneType::Workouts => $n($this->target).' '.Str::plural('workout', (int) $this->target).' done',
            MilestoneType::StepDay => $n($this->target).' steps in a day',
        };
    }

    /** A weight milestone below where the user started is a weight-loss one. */
    public function goesDown(): bool
    {
        return $this->type === MilestoneType::BodyWeight && $this->target < $this->baseline;
    }
}
