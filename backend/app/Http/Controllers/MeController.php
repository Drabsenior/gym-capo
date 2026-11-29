<?php

namespace App\Http\Controllers;

use App\Http\Resources\UserResource;
use Illuminate\Http\Request;

/** @group Account */
class MeController extends Controller
{
    // The app calls this on start-up to check its saved token still works
    // and to learn whether onboarding is done.
    /** Who am I */
    public function __invoke(Request $request): UserResource
    {
        return UserResource::make($request->user()->load('profile'));
    }
}
