<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('weekly_reviews', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->date('week_start'); // the Monday, in the user's timezone
            $table->json('numbers');
            $table->text('summary');
            $table->string('summary_source', 16); // ai | template
            $table->string('model', 64)->nullable();
            $table->string('rejected_reason')->nullable(); // why the AI text wasn't used
            $table->timestamp('generated_at');
            $table->timestamps();

            $table->unique(['user_id', 'week_start']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('weekly_reviews');
    }
};
