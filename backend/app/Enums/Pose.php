<?php

namespace App\Enums;

/** The angle of a body-progress photo. Comparing only makes sense within one. */
enum Pose: string
{
    case Front = 'front';
    case Side = 'side';
    case Back = 'back';
}
