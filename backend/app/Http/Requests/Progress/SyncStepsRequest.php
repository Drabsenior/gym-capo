<?php

namespace App\Http\Requests\Progress;

class SyncStepsRequest extends SyncTrackerRequest
{
    protected function valueRules(): array
    {
        return ['integer', 'between:0,100000'];
    }
}
