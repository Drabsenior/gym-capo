<?php

namespace App\Coach\Model;

final readonly class TextBlock implements Block
{
    public function __construct(public string $text) {}

    public function toArray(): array
    {
        return ['type' => 'text', 'text' => $this->text];
    }
}
