<?php

namespace App\Enums;

/** Where a weigh-in or step count came from. */
enum TrackerSource: string
{
    case Manual = 'manual';
    case Health = 'health'; // Apple Health or Health Connect
}
