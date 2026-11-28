<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // The phone's timezone, so "today" means the user's today, and a
        // secret link for subscribing to the training calendar.
        Schema::table('users', function (Blueprint $table) {
            $table->string('timezone', 64)->default('UTC')->after('pin');
            $table->string('calendar_token', 64)->nullable()->unique()->after('timezone');
        });

        Schema::table('profiles', function (Blueprint $table) {
            $table->unsignedInteger('daily_step_goal')->default(8000)->after('training_days');
        });

        // One weight per day. A second weigh-in on the same day replaces the
        // first, which keeps the chart simple and the trend honest.
        Schema::create('weigh_ins', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->date('date');
            $table->decimal('weight_kg', 5, 1);
            $table->string('source', 16); // manual | health
            $table->timestamps();

            $table->unique(['user_id', 'date']);
        });

        // One step total per day, from the phone's health app or typed in.
        Schema::create('daily_steps', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->date('date');
            $table->unsignedInteger('steps');
            $table->string('source', 16);
            $table->timestamps();

            $table->unique(['user_id', 'date']);
        });

        Schema::create('milestones', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('type', 16);
            // Only for lift milestones.
            $table->foreignId('exercise_id')->nullable()->constrained()->restrictOnDelete();
            $table->decimal('target', 8, 1);
            // Where the user stood when they set it, so a weight milestone
            // can show progress from start to target.
            $table->decimal('baseline', 8, 1)->default(0);
            $table->dateTime('achieved_at')->nullable();
            $table->timestamps();

            $table->index(['user_id', 'achieved_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('milestones');
        Schema::dropIfExists('daily_steps');
        Schema::dropIfExists('weigh_ins');
        Schema::table('profiles', fn (Blueprint $table) => $table->dropColumn('daily_step_goal'));
        Schema::table('users', function (Blueprint $table) {
            $table->dropUnique(['calendar_token']);
            $table->dropColumn(['timezone', 'calendar_token']);
        });
    }
};
