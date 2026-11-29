<?php

namespace App\Coach\Model;

use InvalidArgumentException;

/** One turn: the user's or the assistant's, made of blocks. */
final readonly class Message
{
    /** @param  list<Block>  $blocks */
    public function __construct(public string $role, public array $blocks) {}

    public static function user(string $text): self
    {
        return new self('user', [new TextBlock($text)]);
    }

    /** All the text in the message, joined. */
    public function text(): string
    {
        return implode('', array_map(
            fn (Block $b) => $b instanceof TextBlock ? $b->text : '',
            $this->blocks,
        ));
    }

    /** @return list<ToolUseBlock> */
    public function toolUses(): array
    {
        return array_values(array_filter($this->blocks, fn (Block $b) => $b instanceof ToolUseBlock));
    }

    /** @return list<ToolResultBlock> */
    public function toolResults(): array
    {
        return array_values(array_filter($this->blocks, fn (Block $b) => $b instanceof ToolResultBlock));
    }

    /** @return list<array<string, mixed>> */
    public function blocksToArray(): array
    {
        return array_map(fn (Block $b) => $b->toArray(), $this->blocks);
    }

    /** @param  list<array<string, mixed>>  $blocks */
    public static function fromArray(string $role, array $blocks): self
    {
        return new self($role, array_map(fn (array $b) => match ($b['type']) {
            'text' => new TextBlock($b['text']),
            'tool_use' => new ToolUseBlock($b['id'], $b['name'], $b['input'], $b['meta'] ?? []),
            'tool_result' => new ToolResultBlock($b['tool_use_id'], $b['content'], $b['is_error'] ?? false),
            default => throw new InvalidArgumentException("Unknown block type {$b['type']}"),
        }, $blocks));
    }
}
