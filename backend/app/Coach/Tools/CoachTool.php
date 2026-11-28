<?php

namespace App\Coach\Tools;

use App\Models\User;

/**
 * Something the coach can look up. Tools compute every number the coach
 * quotes (Principle 1): the model reads results, it never does the maths.
 */
interface CoachTool
{
    public function name(): string;

    /** Tells the model when to use it. */
    public function description(): string;

    /** @return array<string, mixed> JSON Schema for the input */
    public function inputSchema(): array;

    /** @return array<string, mixed> Laravel validation rules for the same input */
    public function rules(): array;

    /** What the app shows while it runs: "Looking at your Bench Press". */
    public function label(User $user, array $input): string;

    /** @return array<string, mixed> */
    public function run(User $user, array $input): array;
}
