<?php

namespace App\Coach\Model;

final readonly class ToolUseBlock implements Block
{
    /** @param  array<string, mixed>  $input */
    public function __construct(public string $id, public string $name, public array $input) {}

    public function toArray(): array
    {
        return ['type' => 'tool_use', 'id' => $this->id, 'name' => $this->name, 'input' => $this->input];
    }
}
