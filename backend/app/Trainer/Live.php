<?php

namespace App\Trainer;

/**
 * Sends a live event without letting the WebSocket server decide whether a
 * request succeeds. The message is already saved; if Reverb is down the
 * other side sees it on their next refresh instead of instantly.
 */
final class Live
{
    public static function send(object $event): void
    {
        // broadcast() sends when its return value is destroyed, which
        // happens at the end of this closure, inside rescue()'s try.
        rescue(function () use ($event): void {
            broadcast($event);
        });
    }
}
