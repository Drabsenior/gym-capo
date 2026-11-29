<?php

namespace App\Events;

use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcastNow;

/** "Seen": the reader has read everything up to a message id. */
class TrainerMessagesRead implements ShouldBroadcastNow
{
    public function __construct(public int $linkId, public int $readerId, public int $upToId) {}

    /** @return list<PrivateChannel> */
    public function broadcastOn(): array
    {
        return [new PrivateChannel("coaching.{$this->linkId}")];
    }

    public function broadcastAs(): string
    {
        return 'messages.read';
    }

    /** @return array<string, int> */
    public function broadcastWith(): array
    {
        return ['reader_id' => $this->readerId, 'up_to_id' => $this->upToId];
    }
}
