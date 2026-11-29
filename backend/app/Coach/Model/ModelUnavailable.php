<?php

namespace App\Coach\Model;

use RuntimeException;

/** The model can't answer right now (rate limit, outage). The message is shown to the user. */
class ModelUnavailable extends RuntimeException
{
    public static function busy(): self
    {
        return new self('The coach is catching their breath (the free AI has a per-minute limit). Try again in a minute.');
    }

    public static function down(): self
    {
        return new self("The coach can't reach the AI right now. Try again in a moment.");
    }
}
