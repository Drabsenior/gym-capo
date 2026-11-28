<?php

namespace App\Http\Resources;

use App\Models\Profile;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin Profile */
class ProfileResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'sex' => $this->sex,
            'birth_date' => $this->birth_date->toDateString(),
            'age' => $this->age(),
            'height_cm' => (float) $this->height_cm,
            'start_weight_kg' => (float) $this->start_weight_kg,
            'target_weight_kg' => $this->target_weight_kg === null ? null : (float) $this->target_weight_kg,
            'goal' => $this->goal,
            'experience' => $this->experience,
            'training_days' => $this->training_days,
            'training_days_per_week' => count($this->training_days),
            'daily_step_goal' => $this->daily_step_goal,
            'updated_at' => $this->updated_at,
        ];
    }
}
