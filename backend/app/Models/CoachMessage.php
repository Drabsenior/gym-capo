<?php

namespace App\Models;

use App\Coach\Model\Message;
use App\Coach\Safety\SafetyCategory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['role', 'blocks', 'safety_category', 'model'])]
class CoachMessage extends Model
{
    protected function casts(): array
    {
        return [
            'blocks' => 'array',
            'safety_category' => SafetyCategory::class,
        ];
    }

    /** @return BelongsTo<CoachConversation, $this> */
    public function conversation(): BelongsTo
    {
        return $this->belongsTo(CoachConversation::class, 'coach_conversation_id');
    }

    public function toModelMessage(): Message
    {
        return Message::fromArray($this->role, $this->blocks);
    }
}
