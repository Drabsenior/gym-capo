<?php

namespace App\Coach\Tools;

/** For tools that take no input. */
trait NoInput
{
    public function inputSchema(): array
    {
        return ['type' => 'object', 'properties' => new \stdClass, 'additionalProperties' => false];
    }

    public function rules(): array
    {
        return [];
    }
}
