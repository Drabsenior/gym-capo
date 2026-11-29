<?php

namespace App\Http\Resources;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin User */
class UserResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'phone' => $this->phone,
            'role' => $this->role->value,
            // Only ever sent to the trainer themselves (this resource is
            // only used for the signed-in user).
            'trainer_code' => $this->when($this->isTrainer(), $this->trainer_code),
            // Only included when the controller loaded it. null means the
            // user has not finished onboarding yet.
            'profile' => $this->whenLoaded(
                'profile',
                fn () => $this->profile ? new ProfileResource($this->profile) : null,
            ),
        ];
    }
}
