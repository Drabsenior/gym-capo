<?php

namespace App\Events;

use App\Models\TrainerClient;
use App\Models\TrainerMessage;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcastNow;

/**
 * Goes to the open chat (coaching.{id}) and to the recipient's own channel,
 * so a trainer's client list can bump its unread count without opening
 * every chat.
 */
class TrainerMessageSent implements ShouldBroadcastNow
{
    public function __construct(public TrainerClient $link, public TrainerMessage $message) {}

    /** @return list<PrivateChannel> */
    public function broadcastOn(): array
    {
        $recipient = $this->message->sender_id === $this->link->trainer_id
            ? $this->link->client_id
            : $this->link->trainer_id;

        return [
            new PrivateChannel("coaching.{$this->link->id}"),
            new PrivateChannel("users.{$recipient}"),
        ];
    }

    public function broadcastAs(): string
    {
        return 'message.sent';
    }

    /** @return array<string, mixed> */
    public function broadcastWith(): array
    {
        return ['link_id' => $this->link->id, 'message' => $this->message->present()];
    }
}
