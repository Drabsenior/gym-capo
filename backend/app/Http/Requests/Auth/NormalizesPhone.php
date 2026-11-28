<?php

namespace App\Http\Requests\Auth;

/**
 * Phones are stored in E.164 form (+251912345678), so "+251 91 234 5678"
 * and "+251-912-345-678" end up as the same account.
 */
trait NormalizesPhone
{
    public const PHONE_REGEX = '/^\+[1-9]\d{7,14}$/';

    protected function prepareForValidation(): void
    {
        $this->merge([
            'phone' => preg_replace('/[\s\-().]/', '', (string) $this->input('phone')),
        ]);
    }
}
