<?php

use App\Http\Controllers\Auth\AuthController;
use App\Http\Controllers\ExerciseController;
use App\Http\Controllers\HealthController;
use App\Http\Controllers\MeController;
use App\Http\Controllers\ProfileController;
use App\Http\Controllers\Workouts\WorkoutController;
use App\Http\Controllers\Workouts\WorkoutExerciseController;
use App\Http\Controllers\Workouts\WorkoutSetController;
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

    // Exercise library
    Route::get('/exercises', [ExerciseController::class, 'index']);
    Route::get('/exercises/categories', [ExerciseController::class, 'categories']);
    Route::get('/exercises/{exercise}', [ExerciseController::class, 'show']);
    Route::get('/exercises/{exercise}/suggestion', [ExerciseController::class, 'suggestion']);

    // Workouts. scopeBindings() makes Laravel check that each child in the
    // URL belongs to its parent: /workouts/1/exercises/9 is a 404 if
    // exercise entry 9 is part of workout 2.
    Route::get('/workouts', [WorkoutController::class, 'index']);
    Route::post('/workouts', [WorkoutController::class, 'store']);
    Route::get('/workouts/active', [WorkoutController::class, 'active']);

    Route::scopeBindings()->prefix('/workouts/{workout}')->group(function () {
        Route::get('/', [WorkoutController::class, 'show']);
        Route::post('/finish', [WorkoutController::class, 'finish']);
        Route::delete('/', [WorkoutController::class, 'destroy']);

        Route::post('/exercises', [WorkoutExerciseController::class, 'store']);
        Route::patch('/exercises/{workoutExercise}', [WorkoutExerciseController::class, 'update']);
        Route::delete('/exercises/{workoutExercise}', [WorkoutExerciseController::class, 'destroy']);

        Route::post('/exercises/{workoutExercise}/sets', [WorkoutSetController::class, 'store']);
        Route::patch('/exercises/{workoutExercise}/sets/{set}', [WorkoutSetController::class, 'update']);
        Route::delete('/exercises/{workoutExercise}/sets/{set}', [WorkoutSetController::class, 'destroy']);
    });
});
