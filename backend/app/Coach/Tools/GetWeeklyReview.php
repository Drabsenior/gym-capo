<?php

namespace App\Coach\Tools;

use App\Models\User;
use App\Review\WeeklyNumbers;

/** A week's numbers (the same ones the weekly review screen uses). */
class GetWeeklyReview implements CoachTool
{
    public function __construct(private WeeklyNumbers $numbers) {}

    public function name(): string
    {
        return 'get_weekly_review';
    }

    public function description(): string
    {
        return 'One week of the user\'s training, weight, food, steps and supplement or diet changes, Monday to Sunday. '
            .'Use for "how was my week" questions. Changes listed under "alongside" happened at the same time; they are not proof of cause.';
    }

    public function inputSchema(): array
    {
        return [
            'type' => 'object',
            'properties' => [
                'week' => ['type' => 'string', 'enum' => ['this', 'last'], 'description' => 'This week so far, or last week'],
            ],
        ];
    }

    public function rules(): array
    {
        return ['week' => ['sometimes', 'in:this,last']];
    }

    public function label(User $user, array $input): string
    {
        return ($input['week'] ?? 'this') === 'last' ? 'Reviewing last week' : 'Reviewing this week';
    }

    public function run(User $user, array $input): array
    {
        $day = $user->localToday();
        if (($input['week'] ?? 'this') === 'last') {
            $day = $day->subWeek();
        }

        return $this->numbers->for($user, $day);
    }
}
