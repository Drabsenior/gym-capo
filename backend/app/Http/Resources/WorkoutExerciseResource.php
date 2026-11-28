<?php

namespace App\Http\Resources;

use App\Models\WorkoutExercise;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin WorkoutExercise */
class WorkoutExerciseResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'position' => $this->position,
            'exercise' => ExerciseResource::make($this->whenLoaded('exercise')),
            'equipment_note' => $this->equipment_note,
            'variation' => $this->variation,
            'difficulty' => $this->difficulty,
            'started_at' => $this->started_at,
            'finished_at' => $this->finished_at,
            // Time on this machine, from adding the exercise to rating it.
            'duration_seconds' => $this->finished_at
                ? (int) $this->started_at->diffInSeconds($this->finished_at)
                : null,
            'sets' => WorkoutSetResource::collection($this->whenLoaded('sets')),
        ];
    }
}
