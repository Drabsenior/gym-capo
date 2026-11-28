<?php

namespace App\Http\Requests;

use App\Enums\ExperienceLevel;
use App\Enums\Goal;
use App\Enums\Sex;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

class UpdateProfileRequest extends FormRequest
{
    // Lowest healthy BMI. A target weight below this is refused (Principle 4:
    // safety is enforced in code, not left to the AI).
    public const MIN_TARGET_BMI = 18.5;

    public function authorize(): bool
    {
        // The route already requires a logged-in user, and a user can only
        // ever edit their own profile, so there is nothing more to check.
        return true;
    }

    public function rules(): array
    {
        return [
            'sex' => ['required', Rule::enum(Sex::class)],
            'birth_date' => [
                'required',
                'date_format:Y-m-d',
                'before_or_equal:'.now()->subYears(16)->toDateString(),
                'after:'.now()->subYears(100)->toDateString(),
            ],
            'height_cm' => ['required', 'numeric', 'between:100,250'],
            'start_weight_kg' => ['required', 'numeric', 'between:30,300'],
            'target_weight_kg' => ['nullable', 'numeric', 'between:30,300'],
            'goal' => ['required', Rule::enum(Goal::class)],
            'experience' => ['required', Rule::enum(ExperienceLevel::class)],
            'training_days' => ['required', 'array', 'min:1', 'max:7'],
            'training_days.*' => ['integer', 'between:1,7', 'distinct'],
        ];
    }

    public function messages(): array
    {
        return [
            'birth_date.before_or_equal' => 'You need to be at least 16 to use Gym Capo.',
        ];
    }

    /**
     * Checks that need more than one field. They run after the rules above,
     * and only if those passed.
     */
    public function after(): array
    {
        return [
            function (Validator $validator) {
                if ($validator->errors()->isNotEmpty() || $this->input('target_weight_kg') === null) {
                    return;
                }

                $heightM = $this->float('height_cm') / 100;
                $floorKg = ceil(self::MIN_TARGET_BMI * $heightM * $heightM);

                if ($this->float('target_weight_kg') < $floorKg) {
                    $validator->errors()->add(
                        'target_weight_kg',
                        "That target is below a healthy weight for your height. Choose {$floorKg} kg or more.",
                    );
                }
            },
        ];
    }
}
