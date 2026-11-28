<?php

namespace App\Http\Requests\Body;

use App\Enums\Meal;
use App\Http\Requests\Progress\TrackerDateRules;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/** Several foods into one meal at once: what a meal scan logs after the user checks it. */
class LogFoodBatchRequest extends FormRequest
{
    use TrackerDateRules;

    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'date' => $this->dateRules(),
            'meal' => ['required', Rule::enum(Meal::class)],
            'items' => ['required', 'array', 'min:1', 'max:10'],
            'items.*.food_id' => ['nullable', 'integer', 'exists:foods,id'],
            'items.*.servings' => ['sometimes', 'numeric', 'between:0.25,10'],
            'items.*.name' => ['required_without:items.*.food_id', 'string', 'max:80'],
            'items.*.kcal' => ['required_without:items.*.food_id', 'integer', 'between:0,5000'],
            'items.*.protein_g' => ['sometimes', 'numeric', 'between:0,500'],
            'items.*.carbs_g' => ['sometimes', 'numeric', 'between:0,1000'],
            'items.*.fat_g' => ['sometimes', 'numeric', 'between:0,500'],
        ];
    }

    public function messages(): array
    {
        return $this->dateMessages('date') + [
            'items.*.name.required_without' => 'Every food needs a name.',
            'items.*.kcal.required_without' => 'How many calories? A rough guess is fine.',
        ];
    }
}
