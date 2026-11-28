<?php

namespace App\Http\Resources;

use App\Models\Milestone;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin Milestone */
class MilestoneResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'type' => $this->type,
            'title' => $this->title(),
            'exercise' => $this->exercise_id === null ? null : [
                'id' => $this->exercise_id,
                'name' => $this->exercise?->name,
            ],
            'target' => $this->target,
            'baseline' => $this->baseline,
            // achieved milestones are frozen at 100 %.
            'current' => $this->progress['current'] ?? null,
            'percent' => $this->achieved_at ? 100 : ($this->progress['percent'] ?? 0),
            'achieved_at' => $this->achieved_at,
            'created_at' => $this->created_at,
        ];
    }
}
