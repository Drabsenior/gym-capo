<?php

namespace App\Coach\Model;

/** Everything the model sees for one turn. */
final readonly class ChatRequest
{
    /**
     * @param  list<Message>  $messages  oldest first, starting with a user message
     * @param  list<ToolDefinition>  $tools
     */
    public function __construct(public string $system, public array $messages, public array $tools) {}
}
