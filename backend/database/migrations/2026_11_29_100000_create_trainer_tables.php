<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            // Chosen at sign-up. A trainer coaches clients; a member trains.
            $table->string('role', 16)->default('member')->after('phone');
            // What a trainer hands out: "CAPO-7K2Q9M". Unique, resettable.
            $table->string('trainer_code', 16)->nullable()->unique()->after('role');
        });

        // One row per coaching relationship. Ending it keeps the row (and the
        // chat history), but the trainer loses access to everything shared.
        Schema::create('trainer_clients', function (Blueprint $table) {
            $table->id();
            $table->foreignId('trainer_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('client_id')->constrained('users')->cascadeOnDelete();
            // What the client lets the trainer see. Off until they switch it on.
            $table->boolean('share_workouts')->default(false);
            $table->boolean('share_weight')->default(false);
            $table->boolean('share_food')->default(false);
            $table->timestamp('ended_at')->nullable();
            $table->timestamps();

            $table->index(['client_id', 'ended_at']);
            $table->index(['trainer_id', 'ended_at']);
        });

        Schema::create('trainer_messages', function (Blueprint $table) {
            $table->id();
            $table->foreignId('trainer_client_id')->constrained()->cascadeOnDelete();
            $table->foreignId('sender_id')->constrained('users')->cascadeOnDelete();
            $table->text('body'); // encrypted by the model
            $table->timestamp('read_at')->nullable();
            $table->timestamps();

            $table->index(['trainer_client_id', 'id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('trainer_messages');
        Schema::dropIfExists('trainer_clients');
        Schema::table('users', function (Blueprint $table) {
            $table->dropUnique(['trainer_code']);
            $table->dropColumn(['role', 'trainer_code']);
        });
    }
};
