<?php

namespace App\Http\Requests\Auth;

use App\Enums\Role;
use App\Rules\SecurePin;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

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
            // Anyone can sign up as a trainer: clients only connect through a
            // code the trainer gives them in person, so there's no directory
            // to fake your way into.
            'role' => ['sometimes', Rule::enum(Role::class)],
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
