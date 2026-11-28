<?php

namespace App\Coach\Model;

/** Why a model turn ended. Same values as Anthropic's stop_reason. */
enum StopReason: string
{
    case EndTurn = 'end_turn';    // done talking
    case ToolUse = 'tool_use';    // waiting for tool results
    case MaxTokens = 'max_tokens'; // cut off
    case Refusal = 'refusal';     // declined to answer
}
