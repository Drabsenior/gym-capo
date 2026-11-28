<?php

namespace App\Coach\Model;

/** The model wants a tool run. */
final readonly class ToolCall
{
    public function __construct(public ToolUseBlock $block) {}
}
