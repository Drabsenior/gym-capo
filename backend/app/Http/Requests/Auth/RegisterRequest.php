<?php

namespace App\Http\Requests\Auth;

use App\Rules\SecurePin;
use Illuminate\Foundation\Http\FormRequest;

class RegisterRequest extends FormRequest
{
    use NormalizesPhone;

    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'name' => ['required', 'string', 'max:100'],
            'phone' => ['required', 'string', 'regex:'.self::PHONE_REGEX, 'unique:users,phone'],
            'pin' => ['required', 'string', 'confirmed', new SecurePin],
            // Names the token, e.g. "iOS app", so a user can see and revoke
            // sessions per device later.
            'device_name' => ['required', 'string', 'max:100'],
        ];
    }

    public function messages(): array
    {
        return [
            'phone.regex' => 'That doesn\'t look like a full phone number.',
            'phone.unique' => 'That number already has an account. Try signing in.',
            'pin.confirmed' => 'The two PINs don\'t match.',
        ];
    }
}
