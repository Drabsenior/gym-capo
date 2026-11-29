<?php

namespace App\Http\Controllers;

use App\Http\Requests\UpdateProfileRequest;
use App\Http\Resources\ProfileResource;
use Illuminate\Http\JsonResponse;

/** @group Account */
class ProfileController extends Controller
{
    /**
     * Save the profile
     *
     * PUT replaces the whole profile, so onboarding and later edits use the
     * same endpoint. Responds 201 the first time, 200 after that.
     */
    public function update(UpdateProfileRequest $request): JsonResponse
    {
        $data = $request->validated();
        // Stored sorted (Mon → Sun) so the order the user tapped doesn't matter.
        $data['training_days'] = collect($data['training_days'])->map(fn ($d) => (int) $d)->sort()->values()->all();

        $profile = $request->user()->profile()->updateOrCreate([], $data);

        return ProfileResource::make($profile)
            ->response()
            ->setStatusCode($profile->wasRecentlyCreated ? 201 : 200);
    }
}
