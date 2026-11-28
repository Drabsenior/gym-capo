<?php

namespace App\Http\Requests\Progress;

use App\Enums\MilestoneType;
use App\Http\Requests\UpdateProfileRequest;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

class StoreMilestoneRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        $range = match ($this->enum('type', MilestoneType::class)) {
            MilestoneType::BodyWeight => 'between:30,300',
            MilestoneType::Lift => 'between:1,500',
            MilestoneType::Workouts => 'between:1,1000',
            MilestoneType::StepDay => 'between:1000,100000',
            null => 'min:0',
        };

        return [
            'type' => ['required', Rule::enum(MilestoneType::class)],
            'exercise_id' => [
                Rule::requiredIf($this->input('type') === MilestoneType::Lift->value),
                Rule::prohibitedIf($this->input('type') !== MilestoneType::Lift->value),
                'integer',
                'exists:exercises,id',
            ],
            'target' => ['required', 'numeric', $range],
        ];
    }

    /** The same healthy-weight floor as the profile target (Principle 4). */
    public function after(): array
    {
        return [
            function (Validator $validator) {
                if ($validator->errors()->isNotEmpty() || $this->input('type') !== MilestoneType::BodyWeight->value) {
                    return;
                }

                $heightCm = (float) $this->user()->profile?->height_cm;
                if ($heightCm <= 0) {
                    return;
                }
                $floorKg = ceil(UpdateProfileRequest::MIN_TARGET_BMI * ($heightCm / 100) ** 2);

                if ($this->float('target') < $floorKg) {
                    $validator->errors()->add(
                        'target',
                        "That is below a healthy weight for your height. Choose {$floorKg} kg or more.",
                    );
                }
            },
        ];
    }
}
