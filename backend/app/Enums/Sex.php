<?php

namespace App\Enums;

// Used by the calorie formulas (Mifflin-St Jeor needs it), not for display.
enum Sex: string
{
    case Male = 'male';
    case Female = 'female';
}
