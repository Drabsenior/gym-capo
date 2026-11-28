<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('coach_conversations', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('title', 80)->nullable(); // the first question, shortened
            $table->timestamps();

            $table->index(['user_id', 'updated_at']);
        });

        // Every turn exactly as the model saw it (text, tool calls, tool
        // results), so the conversation can be replayed to the model and
        // audited later. The app is shown only the readable parts.
        Schema::create('coach_messages', function (Blueprint $table) {
            $table->id();
            $table->foreignId('coach_conversation_id')->constrained()->cascadeOnDelete();
            $table->string('role', 16); // user | assistant
            $table->json('blocks');
            // Set when the safety guard answered instead of the model.
            $table->string('safety_category', 32)->nullable();
            $table->string('model', 40)->nullable(); // which model wrote it
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('coach_messages');
        Schema::dropIfExists('coach_conversations');
    }
};
