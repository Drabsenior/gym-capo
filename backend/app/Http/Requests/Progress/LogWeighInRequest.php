<?php

namespace App\Http\Requests\Progress;

use Illuminate\Foundation\Http\FormRequest;

class LogWeighInRequest extends FormRequest
{
    use TrackerDateRules;

    public function authorize(): bool
    {
        return true;
    }

    /** The date is in the URL (PUT /weigh-ins/2026-11-28); validate it like a field. */
    protected function prepareForValidation(): void
    {
        $this->merge(['date' => $this->route('date')]);
    }

    public function rules(): array
    {
        return [
            'date' => $this->dateRules(),
            'weight_kg' => ['required', 'numeric', 'between:30,300'],
        ];
    }

    public function messages(): array
    {
        return $this->dateMessages('date');
    }
}
