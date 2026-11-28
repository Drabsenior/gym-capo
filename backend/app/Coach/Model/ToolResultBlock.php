<?php

namespace App\Coach\Model;

final readonly class ToolResultBlock implements Block
{
    /** @param  array<string, mixed>  $content */
    public function __construct(public string $toolUseId, public array $content, public bool $isError = false) {}

    public function toArray(): array
    {
        return [
            'type' => 'tool_result',
            'tool_use_id' => $this->toolUseId,
            'content' => $this->content,
            'is_error' => $this->isError,
        ];
    }
}
