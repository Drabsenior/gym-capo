<?php

namespace App\Http\Controllers\Coach;

use App\Coach\CoachAgent;
use App\Coach\DailyPlanner;
use App\Coach\Model\ChatModel;
use App\Coach\Model\ModelUnavailable;
use App\Http\Controllers\Controller;
use App\Http\Resources\CoachTranscript;
use App\Models\CoachConversation;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Http\StreamedEvent;
use Illuminate\Support\Facades\Gate;
use Symfony\Component\HttpFoundation\StreamedResponse;
use Throwable;

/** @group AI coach */
class CoachController extends Controller
{
    /** Coach conversations */
    public function index(Request $request): JsonResponse
    {
        $conversations = $request->user()->coachConversations()
            ->latest('updated_at')
            ->limit(50)
            ->get(['id', 'title', 'updated_at']);

        return response()->json(['data' => $conversations]);
    }

    /** New conversation */
    public function store(Request $request, ChatModel $model): JsonResponse
    {
        $conversation = $request->user()->coachConversations()->create();

        return response()->json(['data' => [
            'id' => $conversation->id,
            'title' => null,
            'model' => $model->name(),
            'messages' => [],
        ]], 201);
    }

    /**
     * One conversation
     *
     * "model" lets the app say when it's the practice (fake) coach answering.
     */
    public function show(CoachConversation $conversation, CoachTranscript $transcript, ChatModel $model): JsonResponse
    {
        Gate::authorize('own', $conversation);

        return response()->json(['data' => [
            'id' => $conversation->id,
            'title' => $conversation->title,
            'model' => $model->name(),
            'messages' => $transcript->items($conversation->load('messages')),
        ]]);
    }

    /**
     * Ask the coach (streamed)
     *
     * Sends a message and streams the reply as Server-Sent Events:
     *   event: tool   {"name": "get_exercise_progress", "label": "Looking at your Bench Press"}
     *   event: delta  {"text": "Your bench "}
     *   event: done   {"message_id": 12, "safety": null}
     * The phone shows the words as they arrive instead of waiting for all of them.
     */
    public function send(Request $request, CoachConversation $conversation, CoachAgent $agent): StreamedResponse
    {
        Gate::authorize('own', $conversation);
        $text = trim($request->validate(['text' => ['required', 'string', 'max:2000']])['text']);

        return response()->eventStream(function () use ($agent, $conversation, $text) {
            try {
                $reply = $agent->reply($conversation, $text);
                foreach ($reply as [$event, $data]) {
                    yield new StreamedEvent($event, $data);
                }
                $message = $reply->getReturn();
                yield new StreamedEvent('done', [
                    'message_id' => $message->id,
                    'safety' => $message->safety_category?->value,
                ]);
            } catch (ModelUnavailable $e) {
                yield new StreamedEvent('error', ['message' => $e->getMessage()]);
            } catch (Throwable $e) {
                report($e);
                yield new StreamedEvent('error', ['message' => 'The coach tripped over a dumbbell. Try again in a moment.']);
            }
        }, endStreamWith: null);
    }

    /** Delete a conversation */
    public function destroy(CoachConversation $conversation): Response
    {
        Gate::authorize('own', $conversation);
        $conversation->delete();

        return response()->noContent();
    }

    /**
     * Today's plan
     *
     * Straight from the planner: no model involved.
     */
    public function plan(Request $request, DailyPlanner $planner): JsonResponse
    {
        return response()->json(['data' => $planner->today($request->user())]);
    }
}
