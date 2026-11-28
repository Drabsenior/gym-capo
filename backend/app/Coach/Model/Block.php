<?php

namespace App\Coach\Model;

/*
 * The pieces a chat message is made of. The shapes follow the common
 * tool-use format (Anthropic's Messages API uses the same three), so a real
 * provider only has to translate names, not concepts:
 *
 *   text        what the coach or the user says
 *   tool_use    the model asking to run a tool, with its input
 *   tool_result what the tool returned, sent back to the model
 */

interface Block
{
    /** @return array<string, mixed> */
    public function toArray(): array;
}
