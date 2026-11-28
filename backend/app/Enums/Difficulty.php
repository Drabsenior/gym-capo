<?php

namespace App\Enums;

/** How an exercise felt. Drives the next session's weight suggestion. */
enum Difficulty: string
{
    case Easy = 'easy';
    case Moderate = 'moderate';
    case Hard = 'hard';
    case VeryHard = 'very_hard';
}
