<?php

namespace App\Http\Requests\Auth;

use Illuminate\Foundation\Http\FormRequest;

class LoginRequest extends FormRequest
{
    use NormalizesPhone;

    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'phone' => ['required', 'string', 'regex:'.self::PHONE_REGEX],
            'pin' => ['required', 'string', 'digits:6'],
            'device_name' => ['required', 'string', 'max:100'],
        ];
    }
}
