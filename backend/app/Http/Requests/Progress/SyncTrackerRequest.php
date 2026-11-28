<?php

namespace App\Http\Requests\Progress;

use Illuminate\Foundation\Http\FormRequest;

/**
 * A batch of daily values read from Apple Health or Health Connect:
 * {"entries": [{"date": "2026-11-27", "value": 81.2}, …]}.
 * Each tracker says what a valid value is.
 */
abstract class SyncTrackerRequest extends FormRequest
{
    use TrackerDateRules;

    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'entries' => ['present', 'array', 'max:400'],
            'entries.*.date' => [...$this->dateRules(), 'distinct'],
            'entries.*.value' => ['required', ...$this->valueRules()],
        ];
    }

    /** @return list<string> */
    abstract protected function valueRules(): array;

    public function messages(): array
    {
        return $this->dateMessages('entries.*.date');
    }
}
