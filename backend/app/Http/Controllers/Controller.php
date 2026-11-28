<?php

namespace App\Http\Controllers;

use App\Http\Resources\MilestoneResource;
use App\Models\User;
use App\Services\MilestoneTracker;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

abstract class Controller
{
    /**
     * Milestones this request just completed. Any endpoint that can move a
     * milestone (a weigh-in, steps, a finished workout) returns them as
     * "milestones_achieved", and the app celebrates whatever it finds there.
     */
    protected function milestonesAchieved(User $user): AnonymousResourceCollection
    {
        return MilestoneResource::collection(app(MilestoneTracker::class)->check($user));
    }
}
