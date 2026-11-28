<?php

namespace App\Rules;

use Closure;
use Illuminate\Contracts\Validation\ValidationRule;

/**
 * A 6-digit PIN that isn't trivially guessable.
 *
 * A PIN has only a million combinations, so the few that people pick most
 * (111111, 123456, 654321) are refused outright.
 */
class SecurePin implements ValidationRule
{
    public const LENGTH = 6;

    public function validate(string $attribute, mixed $value, Closure $fail): void
    {
        $pin = (string) $value;

        if (! preg_match('/^\d{'.self::LENGTH.'}$/', $pin)) {
            $fail('Your PIN must be exactly '.self::LENGTH.' digits.');

            return;
        }

        if (count(array_unique(str_split($pin))) === 1) {
            $fail('That PIN is all the same digit. Too easy to guess.');

            return;
        }

        if ($this->isSequence($pin)) {
            $fail('That PIN is a straight run of numbers. Too easy to guess.');
        }
    }

    private function isSequence(string $pin): bool
    {
        $up = $down = true;
        for ($i = 1; $i < strlen($pin); $i++) {
            $step = (int) $pin[$i] - (int) $pin[$i - 1];
            $up = $up && $step === 1;
            $down = $down && $step === -1;
        }

        return $up || $down;
    }
}
