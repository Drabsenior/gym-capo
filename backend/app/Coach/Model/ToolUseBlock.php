<?php

namespace App\Coach\Model;

final readonly class ToolUseBlock implements Block
{
    /**
     * @param  array<string, mixed>  $input
     * @param  array<string, string>  $meta  provider details to send back unchanged
     *                                       next turn (Gemini's call id and thought signature)
     */
    public function __construct(public string $id, public string $name, public array $input, public array $meta = []) {}

    public function toArray(): array
    {
        return ['type' => 'tool_use', 'id' => $this->id, 'name' => $this->name, 'input' => $this->input]
            + ($this->meta === [] ? [] : ['meta' => $this->meta]);
    }
}
