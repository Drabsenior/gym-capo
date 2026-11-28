<?php

namespace App\Coach\Safety;

final readonly class SafetyVerdict
{
    public function __construct(public SafetyCategory $category, public string $reply) {}
}
