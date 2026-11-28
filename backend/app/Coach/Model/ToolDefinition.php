<?php

namespace App\Coach\Model;

/** A tool the model may call: its name, what it's for, and a JSON Schema for its input. */
final readonly class ToolDefinition
{
    /** @param  array<string, mixed>  $inputSchema  JSON Schema for the tool's input */
    public function __construct(public string $name, public string $description, public array $inputSchema) {}
}
