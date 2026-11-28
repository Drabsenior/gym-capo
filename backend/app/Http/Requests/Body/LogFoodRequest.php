<?php

namespace App\Http\Requests\Body;

use App\Enums\Meal;
use App\Http\Requests\Progress\TrackerDateRules;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/**
 * A food from the catalog (food_id + servings), or a custom one (name and
 * calories). Nutrition sent along overrides the catalog's numbers: the
 * user knows their portion better than our estimate does.
 */
class LogFoodRequest extends FormRequest
{
    use TrackerDateRules;

    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        $creating = $this->isMethod('post');
        $sometimes = $creating ? [] : ['sometimes'];

        return [
            'date' => $creating ? $this->dateRules() : ['prohibited'],
            'meal' => [...$sometimes, 'required', Rule::enum(Meal::class)],
            'food_id' => [$creating ? 'nullable' : 'prohibited', 'integer', 'exists:foods,id'],
            'servings' => ['sometimes', 'numeric', 'between:0.25,10'],
            'name' => [$creating ? 'required_without:food_id' : 'sometimes', 'string', 'max:80'],
            'kcal' => [$creating ? 'required_without:food_id' : 'sometimes', 'integer', 'between:0,5000'],
            'protein_g' => ['sometimes', 'numeric', 'between:0,500'],
            'carbs_g' => ['sometimes', 'numeric', 'between:0,1000'],
            'fat_g' => ['sometimes', 'numeric', 'between:0,500'],
        ];
    }

    public function messages(): array
    {
        return $this->dateMessages('date') + [
            'name.required_without' => 'Pick a food or give it a name.',
            'kcal.required_without' => 'How many calories? A rough guess is fine.',
        ];
    }
}
