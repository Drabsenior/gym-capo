<?php

namespace App\Http\Requests\Workouts;

use Illuminate\Foundation\Http\FormRequest;

class StoreWorkoutSetRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        $required = $this->isMethod('POST') ? 'required' : 'sometimes';

        return [
            'weight_kg' => [$required, 'numeric', 'between:0,500'],
            'reps' => [$required, 'integer', 'between:1,100'],
            'is_warmup' => ['sometimes', 'boolean'],
            'rest_seconds' => ['sometimes', 'nullable', 'integer', 'between:0,900'],
        ];
    }
}
