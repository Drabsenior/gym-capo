<?php

namespace App\Http\Requests\Progress;

use Illuminate\Foundation\Http\FormRequest;

class LogStepsRequest extends FormRequest
{
    use TrackerDateRules;

    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $this->merge(['date' => $this->route('date')]);
    }

    public function rules(): array
    {
        return [
            'date' => $this->dateRules(),
            'steps' => ['required', 'integer', 'between:0,100000'],
        ];
    }

    public function messages(): array
    {
        return $this->dateMessages('date');
    }
}
