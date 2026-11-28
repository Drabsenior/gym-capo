<?php

namespace App\Coach\Model;

/** A piece of reply text. */
final readonly class TextDelta
{
    public function __construct(public string $text) {}
}
