<?php

namespace App\Http\Resources;

use App\Coach\Tools\ToolRegistry;
use App\Models\CoachConversation;
use App\Models\CoachMessage;

/**
 * The conversation as the app shows it: the user's questions and the
 * coach's answers. Tool calls and raw results are folded into the answer
 * they led to, as the labels the app shows ("Looking at your Bench Press").
 */
class CoachTranscript
{
    public function __construct(private ToolRegistry $tools) {}

    /** @return list<array<string, mixed>> */
    public function items(CoachConversation $conversation): array
    {
        $user = $conversation->user;
        $items = [];
        $coach = null;

        foreach ($conversation->messages as $m) {
            /** @var CoachMessage $m */
            $message = $m->toModelMessage();

            if ($m->role === 'user' && $message->toolResults() === []) {
                if ($coach !== null) {
                    $items[] = $coach;
                    $coach = null;
                }
                $items[] = ['id' => $m->id, 'role' => 'user', 'text' => $message->text(), 'created_at' => $m->created_at];

                continue;
            }

            $coach ??= ['id' => $m->id, 'role' => 'coach', 'text' => '', 'tools' => [], 'safety' => null, 'created_at' => $m->created_at];
            $coach['id'] = $m->id;
            if ($m->role === 'assistant') {
                $coach['text'] = trim($coach['text']."\n\n".$message->text());
                $coach['safety'] ??= $m->safety_category?->value;
                foreach ($message->toolUses() as $use) {
                    $coach['tools'][] = $this->tools->label($user, $use->name, $use->input);
                }
            }
        }
        if ($coach !== null) {
            $items[] = $coach;
        }

        return $items;
    }
}
