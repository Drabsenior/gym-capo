<?php

namespace App\Http\Controllers\Trainer;

use App\Events\TrainerMessageSent;
use App\Events\TrainerMessagesRead;
use App\Http\Controllers\Controller;
use App\Models\TrainerClient;
use App\Trainer\Live;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Gate;

/**
 * @group Trainer
 *
 * The chat itself, the same for both sides.
 */
class TrainerMessageController extends Controller
{
    public const PAGE = 50;

    /**
     * Chat messages
     *
     * Newest page first; ?before={id} for the page above it. Oldest-first within a page.
     */
    public function index(Request $request, TrainerClient $link): JsonResponse
    {
        Gate::authorize('chat', $link);
        $before = $request->integer('before');

        $page = $link->messages()
            ->when($before > 0, fn ($q) => $q->where('id', '<', $before))
            ->latest('id')
            ->limit(self::PAGE + 1)
            ->get();

        return response()->json([
            'messages' => $page->take(self::PAGE)->reverse()->values()->map->present(),
            'has_more' => $page->count() > self::PAGE,
            'ended' => ! $link->isActive(),
        ]);
    }

    /** Send a message */
    public function store(Request $request, TrainerClient $link): JsonResponse
    {
        Gate::authorize('chat', $link);
        abort_unless($link->isActive(), 409, 'This coaching has ended, so the chat is read-only.');
        $data = $request->validate(['body' => ['required', 'string', 'max:2000']]);

        $message = $link->messages()->create([
            'sender_id' => $request->user()->id,
            'body' => trim($data['body']),
        ]);
        $link->touch();
        Live::send(new TrainerMessageSent($link, $message));

        return response()->json(['message' => $message->present()], 201);
    }

    /**
     * Mark messages read
     *
     * Marks the other side's messages up to an id as read, and tells them.
     */
    public function read(Request $request, TrainerClient $link): Response
    {
        Gate::authorize('chat', $link);
        $upTo = $request->validate(['up_to_id' => ['required', 'integer', 'min:1']])['up_to_id'];
        $reader = $request->user();

        $marked = $link->messages()
            ->where('sender_id', '!=', $reader->id)
            ->where('id', '<=', $upTo)
            ->whereNull('read_at')
            ->update(['read_at' => now()]);

        if ($marked > 0) {
            Live::send(new TrainerMessagesRead($link->id, $reader->id, $upTo));
        }

        return response()->noContent();
    }
}
