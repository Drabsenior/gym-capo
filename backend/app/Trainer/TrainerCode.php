<?php

namespace App\Trainer;

use App\Models\User;

/**
 * The code a trainer gives to clients: "CAPO-7K2Q9M". Six characters from an
 * alphabet without look-alikes (no 0/O, 1/I/L), so it survives being read
 * out across a gym. 31^6 is about 900 million codes, and lookups are
 * rate-limited, so guessing one isn't practical.
 */
final class TrainerCode
{
    public const PREFIX = 'CAPO-';

    private const ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

    public static function generate(): string
    {
        do {
            $code = self::PREFIX;
            for ($i = 0; $i < 6; $i++) {
                $code .= self::ALPHABET[random_int(0, strlen(self::ALPHABET) - 1)];
            }
        } while (User::where('trainer_code', $code)->exists());

        return $code;
    }

    /** "capo 7k2-q9m", "7K2Q9M" → "CAPO-7K2Q9M". null when it can't be a code. */
    public static function normalize(string $input): ?string
    {
        $chars = preg_replace('/[^A-Z0-9]/', '', strtoupper($input));
        if (str_starts_with($chars, 'CAPO')) {
            $chars = substr($chars, 4);
        }

        return preg_match('/^['.self::ALPHABET.']{6}$/', $chars) ? self::PREFIX.$chars : null;
    }
}
