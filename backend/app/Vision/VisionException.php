<?php

namespace App\Vision;

use RuntimeException;

/**
 * Why a photo couldn't be read, in terms the app can act on.
 *
 *  - busy: rate limited or overloaded; try again after $retryAfter seconds
 *  - blocked: the provider's safety filter refused the photo
 *  - failed: anything else (bad key, network, an answer that isn't JSON)
 */
class VisionException extends RuntimeException
{
    public function __construct(
        public readonly string $reason,
        string $message,
        public readonly ?int $retryAfter = null,
    ) {
        parent::__construct($message);
    }

    public static function busy(?int $retryAfter = null): self
    {
        return new self('busy', 'The AI is catching its breath. Try again in a minute.', $retryAfter);
    }

    public static function blocked(): self
    {
        return new self('blocked', "The AI wouldn't look at that photo. Try another angle?");
    }

    public static function failed(string $why): self
    {
        return new self('failed', $why);
    }
}
