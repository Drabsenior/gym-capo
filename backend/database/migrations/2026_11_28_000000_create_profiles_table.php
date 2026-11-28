<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('profiles', function (Blueprint $table) {
            $table->id();
            // unique() makes this one-to-one: a user has at most one profile.
            // cascadeOnDelete() removes the profile when the account is deleted.
            $table->foreignId('user_id')->unique()->constrained()->cascadeOnDelete();
            $table->string('sex', 16);
            $table->date('birth_date');
            $table->decimal('height_cm', 5, 1);
            // Weight at sign-up. Later weigh-ins go in their own table (Phase 3).
            $table->decimal('start_weight_kg', 5, 1);
            $table->decimal('target_weight_kg', 5, 1)->nullable();
            $table->string('goal', 32);
            $table->string('experience', 16);
            // ISO weekdays the user plans to train: 1 = Monday … 7 = Sunday.
            $table->json('training_days');
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('profiles');
    }
};
