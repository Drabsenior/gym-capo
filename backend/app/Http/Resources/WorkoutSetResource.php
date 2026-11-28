<?php

namespace App\Http\Resources;

use App\Models\WorkoutSet;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin WorkoutSet */
class WorkoutSetResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'position' => $this->position,
            'weight_kg' => $this->weight_kg,
            'reps' => $this->reps,
            'is_warmup' => $this->is_warmup,
            'rest_seconds' => $this->rest_seconds,
            'completed_at' => $this->completed_at,
        ];
    }
}
