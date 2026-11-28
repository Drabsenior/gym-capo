<?php

namespace App\Http\Requests\Progress;

class SyncWeighInsRequest extends SyncTrackerRequest
{
    protected function valueRules(): array
    {
        return ['numeric', 'between:30,300'];
    }
}
