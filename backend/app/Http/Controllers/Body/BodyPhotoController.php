<?php

namespace App\Http\Controllers\Body;

use App\Enums\Pose;
use App\Http\Controllers\Controller;
use App\Models\BodyPhoto;
use App\Services\BodyPhotoStore;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;
use RuntimeException;

/** @group Food, body & lifestyle */
class BodyPhotoController extends Controller
{
    /**
     * Body photos
     *
     * Newest first, each with the weigh-in from that day (or the closest before it).
     */
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        $weights = $user->weighIns()->orderBy('date')->get(['date', 'weight_kg']);

        $photos = $user->bodyPhotos()->latest('taken_on')->latest('id')->get()->map(fn (BodyPhoto $p) => [
            ...$this->present($p),
            'weight_kg' => $weights->filter(fn ($w) => $w->date->lte($p->taken_on))->last()?->weight_kg,
        ]);

        return response()->json(['data' => $photos]);
    }

    /** Upload a body photo */
    public function store(Request $request, BodyPhotoStore $store): JsonResponse
    {
        $user = $request->user();
        $data = $request->validate([
            'photo' => ['required', 'file', 'mimes:jpg,jpeg,png,webp', 'max:12288'],
            'pose' => ['required', Rule::enum(Pose::class)],
            'taken_on' => ['required', 'date_format:Y-m-d', 'before_or_equal:'.$user->localToday()->toDateString()],
        ]);

        try {
            $stored = $store->put($user, $request->file('photo'));
        } catch (RuntimeException) {
            throw ValidationException::withMessages(['photo' => "That photo didn't open. Try another one?"]);
        }

        $photo = $user->bodyPhotos()->create([
            'taken_on' => $data['taken_on'],
            'pose' => $data['pose'],
            ...$stored,
        ]);

        return response()->json(['data' => $this->present($photo)], 201);
    }

    /**
     * A body photo image
     *
     * The image itself, decrypted, for its owner only.
     */
    public function image(BodyPhoto $photo, BodyPhotoStore $store): Response
    {
        Gate::authorize('own', $photo);

        return response($store->read($photo->path), 200, [
            'Content-Type' => 'image/jpeg',
            // Private: the phone may cache it, shared caches may not.
            'Cache-Control' => 'private, max-age=86400',
        ]);
    }

    /** Delete a body photo */
    public function destroy(BodyPhoto $photo, BodyPhotoStore $store): Response
    {
        Gate::authorize('own', $photo);
        $store->delete($photo->path);
        $photo->delete();

        return response()->noContent();
    }

    /** @return array<string, mixed> */
    private function present(BodyPhoto $p): array
    {
        return [
            'id' => $p->id,
            'taken_on' => $p->taken_on->toDateString(),
            'pose' => $p->pose,
            'width' => $p->width,
            'height' => $p->height,
        ];
    }
}
