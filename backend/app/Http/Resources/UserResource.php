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
            // Only included when the controller loaded it. null means the
            // user has not finished onboarding yet.
            'profile' => $this->whenLoaded(
                'profile',
                fn () => $this->profile ? new ProfileResource($this->profile) : null,
            ),
        ];
    }
}
