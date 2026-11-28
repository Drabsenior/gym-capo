<?php

namespace App\Http\Resources;

use App\Models\Exercise;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin Exercise */
class ExerciseResource extends JsonResource
{
    /** The long text and credits are only sent for a single exercise. */
    public bool $detailed = false;

    public function detailed(): static
    {
        $this->detailed = true;

        return $this;
    }

    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'category' => $this->category,
            'primary_muscles' => $this->primary_muscles,
            'secondary_muscles' => $this->secondary_muscles,
            'equipment' => $this->equipment,
            'image_url' => $this->image_url,
            $this->mergeWhen($this->detailed, fn () => [
                'description' => $this->description,
                'attribution' => $this->wger_uuid === null ? null : [
                    'source' => 'wger.de',
                    'license' => $this->license,
                    'author' => $this->license_author,
                ],
            ]),
        ];
    }
}
