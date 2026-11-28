<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // One gym visit.
        Schema::create('workouts', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('name', 60)->nullable();
            $table->dateTime('started_at');
            $table->dateTime('finished_at')->nullable(); // null = in progress
            $table->timestamps();

            $table->index(['user_id', 'finished_at']);
        });

        // One exercise within a visit: which machine, which variation, how
        // long it took, and how hard it felt.
        Schema::create('workout_exercises', function (Blueprint $table) {
            $table->id();
            $table->foreignId('workout_id')->constrained()->cascadeOnDelete();
            // restrictOnDelete: an exercise that appears in someone's history
            // can't be deleted from the library.
            $table->foreignId('exercise_id')->constrained()->restrictOnDelete();
            $table->unsignedSmallInteger('position');
            $table->string('equipment_note', 100)->nullable(); // "Hammer Strength #3"
            $table->string('variation', 50)->nullable(); // "Wide grip"
            $table->string('difficulty', 16)->nullable();
            $table->dateTime('started_at');
            $table->dateTime('finished_at')->nullable();
            $table->timestamps();
        });

        Schema::create('workout_sets', function (Blueprint $table) {
            $table->id();
            $table->foreignId('workout_exercise_id')->constrained()->cascadeOnDelete();
            $table->unsignedSmallInteger('position');
            $table->decimal('weight_kg', 6, 2);
            $table->unsignedSmallInteger('reps');
            $table->boolean('is_warmup')->default(false);
            // The rest the user chose after this set; the app reuses it as
            // the default next time.
            $table->unsignedSmallInteger('rest_seconds')->nullable();
            $table->dateTime('completed_at');
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('workout_sets');
        Schema::dropIfExists('workout_exercises');
        Schema::dropIfExists('workouts');
    }
};
