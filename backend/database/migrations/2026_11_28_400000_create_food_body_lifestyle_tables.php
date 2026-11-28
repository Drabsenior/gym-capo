<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // A small built-in catalog. Values are per serving and approximate:
        // the app shows them as estimates the user can change.
        Schema::create('foods', function (Blueprint $table) {
            $table->id();
            $table->string('name', 80)->unique();
            $table->string('emoji', 16);
            $table->string('category', 24)->index(); // ethiopian, protein, carbs, fruit, snack, drink, meal
            $table->string('serving', 40);           // "1 piece (150 g)"
            $table->unsignedSmallInteger('kcal');
            $table->decimal('protein_g', 5, 1);
            $table->decimal('carbs_g', 5, 1);
            $table->decimal('fat_g', 5, 1);
            $table->timestamps();
        });

        // What the user ate. Nutrition is copied onto the entry (servings ×
        // the food's values) so editing one entry, or the catalog later,
        // never rewrites history.
        Schema::create('food_entries', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->date('date');
            $table->string('meal', 16); // breakfast | lunch | dinner | snack
            $table->foreignId('food_id')->nullable()->constrained('foods')->nullOnDelete();
            $table->string('name', 80);
            $table->decimal('servings', 4, 2)->default(1);
            $table->unsignedSmallInteger('kcal');
            $table->decimal('protein_g', 5, 1)->default(0);
            $table->decimal('carbs_g', 5, 1)->default(0);
            $table->decimal('fat_g', 5, 1)->default(0);
            $table->timestamps();

            $table->index(['user_id', 'date']);
        });

        // Body-progress photos. The file is encrypted on disk; this row only
        // says where it is. Never sent to an AI (Principle 3).
        Schema::create('body_photos', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->date('taken_on');
            $table->string('pose', 8); // front | side | back
            $table->string('path');
            $table->unsignedSmallInteger('width');
            $table->unsignedSmallInteger('height');
            $table->timestamps();

            $table->index(['user_id', 'taken_on']);
        });

        // Supplements and diet changes, so later the weekly review can line
        // them up against weight and training (correlation, not cause).
        Schema::create('lifestyle_changes', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('kind', 16); // supplement | diet
            $table->string('name', 60);
            $table->string('dose', 40)->nullable(); // "5 g a day"
            $table->date('started_on');
            $table->date('stopped_on')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('lifestyle_changes');
        Schema::dropIfExists('body_photos');
        Schema::dropIfExists('food_entries');
        Schema::dropIfExists('foods');
    }
};
