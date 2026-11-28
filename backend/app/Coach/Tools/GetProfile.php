<?php

namespace App\Coach\Tools;

use App\Models\User;

class GetProfile implements CoachTool
{
    use NoInput;

    private const DAYS = [1 => 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

    public function name(): string
    {
        return 'get_profile';
    }

    public function description(): string
    {
        return "The user's profile: age, sex, height, starting and target weight, goal, experience, training days and daily step goal.";
    }

    public function label(User $user, array $input): string
    {
        return 'Reading your profile';
    }

    public function run(User $user, array $input): array
    {
        $p = $user->profile;
        if ($p === null) {
            return ['has_profile' => false];
        }

        return [
            'has_profile' => true,
            'first_name' => strtok($user->name, ' '),
            'age' => $p->age(),
            'sex' => $p->sex->value,
            'height_cm' => (float) $p->height_cm,
            'start_weight_kg' => (float) $p->start_weight_kg,
            'target_weight_kg' => $p->target_weight_kg === null ? null : (float) $p->target_weight_kg,
            'goal' => $p->goal->value,
            'experience' => $p->experience->value,
            'training_days' => array_map(fn (int $d) => self::DAYS[$d], $p->training_days),
            'daily_step_goal' => $p->daily_step_goal,
        ];
    }
}
