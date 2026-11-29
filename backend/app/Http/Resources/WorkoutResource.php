<?php

namespace App\Http\Resources;

use App\Models\Workout;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin Workout */
class WorkoutResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'started_at' => $this->started_at,
            'finished_at' => $this->finished_at,
            'summary' => $this->summary(),
            'exercises' => WorkoutExerciseResource::collection($this->whenLoaded('workoutExercises')),
            // The plan it was started from: the app offers these as "up next".
            'routine' => $this->when($this->routine_id !== null, fn () => [
                'id' => $this->routine->id,
                'name' => $this->routine->name,
                'exercises' => $this->routine->exercises->map->present()->all(),
            ]),
        ];
    }
}
