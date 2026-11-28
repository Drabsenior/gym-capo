<?php

namespace App\Http\Requests\Workouts;

use App\Enums\Difficulty;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateWorkoutExerciseRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        // `sometimes`: only validate fields that were sent, so the app can
        // update just the difficulty, or just the machine.
        return [
            'difficulty' => ['sometimes', 'nullable', Rule::enum(Difficulty::class)],
            'equipment_note' => ['sometimes', 'nullable', 'string', 'max:100'],
            'variation' => ['sometimes', 'nullable', 'string', 'max:50'],
        ];
    }
}
