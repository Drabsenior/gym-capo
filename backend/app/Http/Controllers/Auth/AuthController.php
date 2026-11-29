<?php

namespace App\Http\Controllers\Auth;

use App\Enums\Role;
use App\Http\Controllers\Controller;
use App\Http\Requests\Auth\LoginRequest;
use App\Http\Requests\Auth\RegisterRequest;
use App\Http\Resources\UserResource;
use App\Models\User;
use App\Trainer\TrainerCode;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Validation\ValidationException;

/** @group Auth */
class AuthController extends Controller
{
    /** Wrong PINs allowed per phone before it is locked. */
    public const MAX_PIN_ATTEMPTS = 5;

    public const LOCKOUT_SECONDS = 15 * 60;

    /**
     * Sign up
     *
     * @unauthenticated
     */
    public function register(RegisterRequest $request): JsonResponse
    {
        // validated() returns only the fields that have rules, so extra
        // input (say, "is_admin": true) never reaches the model.
        $data = $request->validated();

        $role = Role::tryFrom($data['role'] ?? '') ?? Role::Member;
        $user = User::create([
            'name' => $data['name'],
            'phone' => $data['phone'],
            'pin' => $data['pin'], // the 'hashed' cast hashes it
            'role' => $role,
        ]);
        if ($role === Role::Trainer) {
            $user->forceFill(['trainer_code' => TrainerCode::generate()])->save();
        }

        return $this->withToken($user, $data['device_name'])
            ->response()
            ->setStatusCode(201);
    }

    /**
     * Log in
     *
     * @unauthenticated
     */
    public function login(LoginRequest $request): UserResource
    {
        $data = $request->validated();

        // A 6-digit PIN can be guessed by brute force, so failures are
        // counted per phone number. Unlike the per-IP route limit, switching
        // networks doesn't reset this.
        $key = 'pin-attempts:'.$data['phone'];

        if (RateLimiter::tooManyAttempts($key, self::MAX_PIN_ATTEMPTS)) {
            $minutes = (int) ceil(RateLimiter::availableIn($key) / 60);

            throw ValidationException::withMessages([
                'pin' => "Too many wrong PINs. Try again in {$minutes} min.",
            ])->status(429);
        }

        $user = User::where('phone', $data['phone'])->first();

        if (! $user?->pin || ! Hash::check($data['pin'], $user->pin)) {
            RateLimiter::hit($key, self::LOCKOUT_SECONDS);

            // Same message whether the phone or the PIN was wrong, so the
            // endpoint can't be used to find out who has an account.
            throw ValidationException::withMessages([
                'pin' => 'That phone number and PIN don\'t match.',
            ]);
        }

        RateLimiter::clear($key);

        return $this->withToken($user, $data['device_name']);
    }

    /** Log out (this device) */
    public function logout(Request $request): Response
    {
        // Revokes only this device's token; other devices stay signed in.
        $request->user()->currentAccessToken()->delete();

        return response()->noContent();
    }

    private function withToken(User $user, string $deviceName): UserResource
    {
        $token = $user->createToken($deviceName)->plainTextToken;

        return UserResource::make($user->load('profile'))
            ->additional(['token' => $token]);
    }
}
