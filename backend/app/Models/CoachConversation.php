<?php

namespace App\Models;

use App\Coach\Model\Message;
use Database\Factories\CoachConversationFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable(['title'])]
class CoachConversation extends Model
{
    /** @use HasFactory<CoachConversationFactory> */
    use HasFactory;

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    /** @return HasMany<CoachMessage, $this> */
    public function messages(): HasMany
    {
        return $this->hasMany(CoachMessage::class)->orderBy('id');
    }

    /**
     * The last $limit messages for the model, oldest first. Never starts
     * on a tool result or a tool call: those only make sense next to the
     * message they answer.
     *
     * @return list<Message>
     */
    public function history(int $limit): array
    {
        $rows = $this->messages()->reorder('id', 'desc')->limit($limit)->get()->reverse()->values();
        $messages = $rows->map(fn (CoachMessage $m) => $m->toModelMessage())->all();

        while ($messages !== [] && ($messages[0]->role !== 'user' || $messages[0]->toolResults() !== [])) {
            array_shift($messages);
        }

        return $messages;
    }
}
