<?php

namespace App\Enums;

enum MilestoneType: string
{
    case BodyWeight = 'body_weight'; // reach a weight (down or up)
    case Lift = 'lift';              // lift a weight on one exercise
    case Workouts = 'workouts';      // finish this many workouts
    case StepDay = 'step_day';       // walk this many steps in one day
}
