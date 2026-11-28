<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('exercises', function (Blueprint $table) {
            $table->id();
            // wger's id for the exercise, so re-running the import updates
            // rows instead of duplicating them.
            $table->uuid('wger_uuid')->nullable()->unique();
            $table->string('name')->index();
            $table->string('category', 32)->index(); // Chest, Back, Legs…
            $table->json('primary_muscles');
            $table->json('secondary_muscles');
            $table->json('equipment');
            $table->text('description')->nullable();
            $table->string('image_url')->nullable();
            // wger data is CC-BY-SA: the app must credit the author.
            $table->string('license', 32)->nullable();
            $table->string('license_author')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('exercises');
    }
};
