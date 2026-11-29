<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // A saved workout plan, usually imported from a video.
        Schema::create('routines', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('name', 80);
            $table->string('source', 16); // tiktok | youtube | instagram | video | manual
            $table->string('source_url', 500)->nullable();
            $table->string('source_author', 120)->nullable();
            $table->text('notes')->nullable();
            $table->timestamps();
        });

        Schema::create('routine_exercises', function (Blueprint $table) {
            $table->id();
            $table->foreignId('routine_id')->constrained()->cascadeOnDelete();
            $table->foreignId('exercise_id')->constrained()->cascadeOnDelete();
            $table->unsignedTinyInteger('position');
            $table->unsignedTinyInteger('sets');
            $table->string('reps', 16); // "10", "8-12", "30s"
            $table->unsignedSmallInteger('rest_seconds')->nullable();
            $table->string('note', 160)->nullable();
            $table->timestamps();
        });

        Schema::table('workouts', function (Blueprint $table) {
            $table->foreignId('routine_id')->nullable()->after('user_id')->constrained()->nullOnDelete();
        });
    }

    public function down(): void
    {
        Schema::table('workouts', fn (Blueprint $table) => $table->dropConstrainedForeignId('routine_id'));
        Schema::dropIfExists('routine_exercises');
        Schema::dropIfExists('routines');
    }
};
