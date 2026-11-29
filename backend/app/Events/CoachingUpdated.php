<?php

namespace App\Events;

use App\Models\TrainerClient;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcastNow;

/**
 * A client connected, changed what they share, or ended the coaching. The
 * trainer's screens refresh; an ended chat turns read-only on both sides.
 */
class CoachingUpdated implements ShouldBroadcastNow
{
    public const STARTED = 'started';

    public const SHARING = 'sharing';

    public const ENDED = 'ended';

    public function __construct(public TrainerClient $link, public string $reason) {}

    /** @return list<PrivateChannel> */
    public function broadcastOn(): array
    {
        return [
            new PrivateChannel("coaching.{$this->link->id}"),
            new PrivateChannel("users.{$this->link->trainer_id}"),
        ];
    }

    public function broadcastAs(): string
    {
        return 'coaching.updated';
    }

    /** @return array<string, mixed> */
    public function broadcastWith(): array
    {
        return [
            'link_id' => $this->link->id,
            'reason' => $this->reason,
            'sharing' => $this->link->sharing(),
            'ended' => ! $this->link->isActive(),
        ];
    }
}
