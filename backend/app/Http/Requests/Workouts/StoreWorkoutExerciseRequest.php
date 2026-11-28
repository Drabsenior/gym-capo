<?php

namespace App\Http\Requests\Workouts;

use Illuminate\Foundation\Http\FormRequest;

class StoreWorkoutExerciseRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true; // ownership is checked by the policy in the controller
    }

    public function rules(): array
    {
        return [
            'exercise_id' => ['required', 'integer', 'exists:exercises,id'],
            'equipment_note' => ['nullable', 'string', 'max:100'],
            'variation' => ['nullable', 'string', 'max:50'],
        ];
    }
}
