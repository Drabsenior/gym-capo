<?php

namespace App\Coach\Model;

/** The end of one model turn, and why it stopped. */
final readonly class Finished
{
    public function __construct(public StopReason $reason) {}
}
