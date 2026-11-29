<?php

use App\Http\Controllers\Account\AccountController;
use App\Http\Controllers\Auth\AuthController;
use App\Http\Controllers\Body\BodyPhotoController;
use App\Http\Controllers\Body\FoodController;
use App\Http\Controllers\Body\LifestyleController;
use App\Http\Controllers\Coach\CoachController;
use App\Http\Controllers\ExerciseController;
use App\Http\Controllers\FormCheck\FormCheckController;
use App\Http\Controllers\HealthController;
use App\Http\Controllers\Import\ImportController;
use App\Http\Controllers\MeController;
use App\Http\Controllers\ProfileController;
use App\Http\Controllers\Progress\CalendarController;
use App\Http\Controllers\Progress\MilestoneController;
use App\Http\Controllers\Progress\StepsController;
use App\Http\Controllers\Progress\WeighInController;
use App\Http\Controllers\RealtimeController;
use App\Http\Controllers\Review\WeeklyReviewController;
use App\Http\Controllers\Routines\RoutineController;
use App\Http\Controllers\Scan\ScanController;
use App\Http\Controllers\Trainer\ClientController;
use App\Http\Controllers\Trainer\MyTrainerController;
use App\Http\Controllers\Trainer\TrainerMessageController;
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

// The phone's calendar app subscribes to this. It can't log in, so the
// unguessable token in the address is the key.
Route::get('/calendar/feed/{token}.ics', [CalendarController::class, 'feed'])
    ->where('token', '[A-Za-z0-9]{40}')
    ->middleware('throttle:60,1')
    ->name('calendar.feed');

// Everything below needs a valid Bearer token. "timezone" saves the phone's
// timezone from the X-Timezone header, so "today" is the user's today.
Route::middleware(['auth:sanctum', 'timezone'])->group(function () {
    Route::get('/me', MeController::class);
    // Principle 3: a copy of everything, or nothing left at all.
    Route::get('/me/export', [AccountController::class, 'export'])->middleware('throttle:5,60');
    Route::delete('/me', [AccountController::class, 'destroy'])->middleware('throttle:5,1');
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

    // Trackers. Dates are the user's calendar days: PUT /weigh-ins/2026-11-28.
    $date = '[0-9]{4}-[0-9]{2}-[0-9]{2}';
    Route::get('/weigh-ins', [WeighInController::class, 'index']);
    Route::post('/weigh-ins/sync', [WeighInController::class, 'sync']);
    Route::put('/weigh-ins/{date}', [WeighInController::class, 'upsert'])->where('date', $date);
    Route::delete('/weigh-ins/{date}', [WeighInController::class, 'destroy'])->where('date', $date);

    Route::get('/steps', [StepsController::class, 'index']);
    Route::post('/steps/sync', [StepsController::class, 'sync']);
    Route::put('/steps/goal', [StepsController::class, 'goal']);
    Route::put('/steps/{date}', [StepsController::class, 'upsert'])->where('date', $date);

    Route::get('/milestones', [MilestoneController::class, 'index']);
    Route::post('/milestones', [MilestoneController::class, 'store']);
    Route::delete('/milestones/{milestone}', [MilestoneController::class, 'destroy']);

    Route::get('/calendar', [CalendarController::class, 'month']);
    Route::get('/calendar/link', [CalendarController::class, 'link']);
    Route::post('/calendar/link/reset', [CalendarController::class, 'resetLink']);

    // AI coach. Sending a message streams the reply (text/event-stream).
    Route::get('/coach/plan/today', [CoachController::class, 'plan']);
    Route::get('/coach/conversations', [CoachController::class, 'index']);
    Route::post('/coach/conversations', [CoachController::class, 'store']);
    Route::get('/coach/conversations/{conversation}', [CoachController::class, 'show']);
    Route::post('/coach/conversations/{conversation}/messages', [CoachController::class, 'send'])
        ->middleware('throttle:coach');
    Route::delete('/coach/conversations/{conversation}', [CoachController::class, 'destroy']);

    // Food log. Every change answers with the whole day (totals included).
    Route::get('/foods', [FoodController::class, 'foods']);
    Route::get('/food-log', [FoodController::class, 'day']);
    Route::post('/food-log', [FoodController::class, 'store']);
    Route::post('/food-log/batch', [FoodController::class, 'storeMany']);
    Route::patch('/food-log/{entry}', [FoodController::class, 'update']);
    Route::delete('/food-log/{entry}', [FoodController::class, 'destroy']);

    // Private body-progress photos (encrypted at rest, never sent to an AI).
    Route::get('/body-photos', [BodyPhotoController::class, 'index']);
    Route::post('/body-photos', [BodyPhotoController::class, 'store'])->middleware('throttle:30,1');
    Route::get('/body-photos/{photo}/image', [BodyPhotoController::class, 'image']);
    Route::delete('/body-photos/{photo}', [BodyPhotoController::class, 'destroy']);

    // Supplements and diet changes.
    Route::get('/lifestyle-changes', [LifestyleController::class, 'index']);
    Route::post('/lifestyle-changes', [LifestyleController::class, 'store']);
    Route::patch('/lifestyle-changes/{change}', [LifestyleController::class, 'update']);
    Route::delete('/lifestyle-changes/{change}', [LifestyleController::class, 'destroy']);

    // Weekly review: numbers from code, words from the AI (checked).
    Route::get('/weekly-review', [WeeklyReviewController::class, 'show'])->middleware('throttle:coach');

    // Camera: photos go to the vision model and are then discarded.
    Route::middleware('throttle:vision')->group(function () {
        Route::post('/scan/equipment', [ScanController::class, 'equipment']);
        Route::post('/scan/meal', [ScanController::class, 'meal']);
        Route::post('/imports/link', [ImportController::class, 'link']);
        Route::post('/imports/video', [ImportController::class, 'video']);
        Route::post('/form-checks', [FormCheckController::class, 'store']);
    });

    // Saved routines (imported workouts), and starting one.
    Route::get('/routines', [RoutineController::class, 'index']);
    Route::post('/routines', [RoutineController::class, 'store']);
    Route::delete('/routines/{routine}', [RoutineController::class, 'destroy']);
    Route::post('/routines/{routine}/start', [RoutineController::class, 'start']);
    Route::get('/equipment', [ScanController::class, 'catalog']);
    Route::get('/equipment/{key}', [ScanController::class, 'show'])->where('key', '[a-z_]+');

    // Human trainer. A member connects with the trainer's code and picks
    // what to share; the trainer sees only that. Live updates go over
    // Reverb (routes/channels.php); these endpoints are the source of truth.
    Route::middleware('role:member')->prefix('trainer')->group(function () {
        Route::get('/', [MyTrainerController::class, 'show']);
        Route::post('/lookup', [MyTrainerController::class, 'lookup'])->middleware('throttle:trainer-code');
        Route::post('/', [MyTrainerController::class, 'store'])->middleware('throttle:trainer-code');
        Route::patch('/sharing', [MyTrainerController::class, 'sharing']);
        Route::delete('/', [MyTrainerController::class, 'destroy']);
    });
    Route::middleware('role:trainer')->group(function () {
        Route::get('/clients', [ClientController::class, 'index']);
        Route::get('/clients/{link}/progress', [ClientController::class, 'progress']);
        Route::post('/trainer-code/reset', [ClientController::class, 'resetCode']);
    });
    Route::get('/realtime', RealtimeController::class);
    Route::get('/coaching/{link}/messages', [TrainerMessageController::class, 'index']);
    Route::post('/coaching/{link}/messages', [TrainerMessageController::class, 'store'])->middleware('throttle:chat');
    Route::post('/coaching/{link}/read', [TrainerMessageController::class, 'read']);
});
