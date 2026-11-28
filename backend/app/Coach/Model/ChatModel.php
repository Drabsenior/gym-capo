<?php

namespace App\Coach\Model;

/**
 * Anything that can carry on the coach conversation: the fake now, a real
 * provider later. It streams: text arrives in small pieces as it's written,
 * tool calls arrive whole, and the stream always ends with Finished.
 */
interface ChatModel
{
    public function name(): string;

    /** @return iterable<TextDelta|ToolCall|Finished> */
    public function stream(ChatRequest $request): iterable;
}
