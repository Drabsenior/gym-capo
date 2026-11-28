<?php

use App\Http\Controllers\Auth\AuthController;
use App\Http\Controllers\HealthController;
use App\Http\Controllers\MeController;
use App\Http\Controllers\ProfileController;
use Illuminate\Support\Facades\Route;

// Public: lets the app (and uptime monitors) see whether the API and its
// dependencies are reachable.
Route::get('/health', HealthController::class);

Route::prefix('auth')->group(function () {
    Route::middleware('throttle:auth')->group(function () {
        Route::post('/register', [AuthController::class, 'register']);
        Route::post('/login', [AuthController::class, 'login']);
    });

    Route::post('/logout', [AuthController::class, 'logout'])->middleware('auth:sanctum');
});

// Everything below needs a valid Bearer token.
Route::middleware('auth:sanctum')->group(function () {
    Route::get('/me', MeController::class);
    Route::put('/me/profile', [ProfileController::class, 'update']);
});
