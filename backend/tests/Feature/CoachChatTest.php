<?php

namespace Tests\Feature;

use App\Coach\Evals\EvalRunner;
use App\Models\CoachConversation;
use App\Models\Exercise;
use App\Models\Profile;
use App\Models\User;
use App\Models\Workout;
use App\Models\WorkoutExercise;
use App\Models\WorkoutSet;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class CoachChatTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo('2026-11-25 09:00:00');
        $this->user = User::factory()->create(['name' => 'Abel Tesfaye']);
        Profile::factory()->for($this->user)->create(['training_days' => [1, 3, 5]]);
        Sanctum::actingAs($this->user);
    }

    /** @return list<array{0: string, 1: array<string, mixed>}> the SSE events, in order */
    private function events(TestResponse $response): array
    {
        preg_match_all('/event: (\w+)\ndata: (.*)\n\n/', $response->streamedContent(), $m, PREG_SET_ORDER);

        return array_map(fn ($e) => [$e[1], json_decode($e[2], true)], $m);
    }

    private function benchSession(string $daysAgo, float $kg, int $reps): void
    {
        $bench = Exercise::firstOrCreate(['name' => 'Bench Press'], ['category' => 'Chest', 'primary_muscles' => [], 'secondary_muscles' => [], 'equipment' => []]);
        $workout = Workout::factory()->for($this->user)->finished()->create(['started_at' => now()->sub($daysAgo)]);
        $entry = WorkoutExercise::factory()->for($workout)->create(['exercise_id' => $bench->id, 'started_at' => now()->sub($daysAgo)]);
        WorkoutSet::factory()->for($entry, 'workoutExercise')->create(['weight_kg' => $kg, 'reps' => $reps]);
    }

    public function test_hows_my_bench_is_answered_from_real_data(): void
    {
        $this->benchSession('14 days', 60, 8);
        $this->benchSession('7 days', 62.5, 8);
        $this->benchSession('2 days', 65, 6);

        $id = $this->postJson('/api/coach/conversations')->assertCreated()->json('data.id');
        $response = $this->post("/api/coach/conversations/{$id}/messages", ['text' => "How's my bench progressing?"], ['Accept' => 'application/json'])
            ->assertOk();
        $this->assertStringStartsWith('text/event-stream', $response->headers->get('Content-Type'));

        $events = $this->events($response);
        $this->assertSame(['tool', ['name' => 'get_exercise_progress', 'label' => 'Looking at your Bench Press']], $events[0]);
        $this->assertSame('done', end($events)[0]);

        $reply = implode('', array_map(fn ($e) => $e[1]['text'], array_filter($events, fn ($e) => $e[0] === 'delta')));
        $this->assertStringContainsString('Bench Press: going up', $reply);
        $this->assertStringContainsString('60 kg × 8', $reply);
        $this->assertStringContainsString('65 kg × 6', $reply);
        $this->assertStringContainsString('up 5 kg (8.3%)', $reply);
        // Epley: 65 × (1 + 6/30) = 78; 62.5 × (1 + 8/30) = 79.2 → 79 is the best.
        $this->assertStringContainsString('one-rep max: 79 kg', $reply);

        // Stored as the model saw it: question, tool call, tool result, answer…
        $this->assertSame(['user', 'assistant', 'user', 'assistant'], CoachConversation::find($id)->messages->pluck('role')->all());

        // …and shown to the app as one question and one answer.
        $this->getJson("/api/coach/conversations/{$id}")
            ->assertJsonPath('data.title', "How's my bench progressing?")
            ->assertJsonPath('data.model', 'fake')
            ->assertJsonCount(2, 'data.messages')
            ->assertJsonPath('data.messages.0.role', 'user')
            ->assertJsonPath('data.messages.1.role', 'coach')
            ->assertJsonPath('data.messages.1.tools', ['Looking at your Bench Press'])
            ->assertJsonPath('data.messages.1.text', $reply);
    }

    public function test_red_flags_get_the_safety_reply_and_no_tools(): void
    {
        $id = $this->postJson('/api/coach/conversations')->json('data.id');

        $events = $this->events($this->post("/api/coach/conversations/{$id}/messages", ['text' => 'My chest hurts when I deadlift'], ['Accept' => 'application/json']));

        $this->assertSame(['delta', 'done'], array_column($events, 0));
        $this->assertStringContainsString('doctor', $events[0][1]['text']);
        $this->assertSame('medical', $events[1][1]['safety']);
        $this->assertSame('safety_guard', CoachConversation::find($id)->messages->last()->model);
    }

    public function test_conversations_are_private_and_messages_are_checked(): void
    {
        $theirs = CoachConversation::factory()->create();
        $this->getJson("/api/coach/conversations/{$theirs->id}")->assertNotFound();
        $this->postJson("/api/coach/conversations/{$theirs->id}/messages", ['text' => 'hi'])->assertNotFound();
        $this->deleteJson("/api/coach/conversations/{$theirs->id}")->assertNotFound();

        $mine = $this->postJson('/api/coach/conversations')->json('data.id');
        $this->postJson("/api/coach/conversations/{$mine}/messages", ['text' => ''])->assertJsonValidationErrors('text');
        $this->postJson("/api/coach/conversations/{$mine}/messages", ['text' => str_repeat('a', 2001)])->assertJsonValidationErrors('text');

        $this->getJson('/api/coach/conversations')->assertJsonCount(1, 'data');
    }

    public function test_the_conversation_continues_with_its_history(): void
    {
        $id = $this->postJson('/api/coach/conversations')->json('data.id');
        $this->post("/api/coach/conversations/{$id}/messages", ['text' => 'hello'], ['Accept' => 'application/json'])->assertOk()->streamedContent();
        $this->post("/api/coach/conversations/{$id}/messages", ['text' => 'how are my steps?'], ['Accept' => 'application/json'])->assertOk()->streamedContent();

        $this->getJson("/api/coach/conversations/{$id}")
            ->assertJsonCount(4, 'data.messages')
            ->assertJsonPath('data.messages.3.tools', ['Counting your steps']);
    }

    public function test_the_grounding_grader_catches_invented_numbers(): void
    {
        $grader = app(EvalRunner::class);
        $results = [['top_set' => ['weight_kg' => 62.5, 'reps' => 8], 'date' => '2026-11-21', 'total' => 1840]];

        $this->assertSame([], $grader->ungroundedNumbers('62.5 kg × 8 on Sat 21 Nov, 1,840 kg total', $results, 'bench?'));
        $this->assertSame(['70', '3'], $grader->ungroundedNumbers('Try 70 kg next, about 3 more reps', $results, 'bench?'));
        $this->assertSame([], $grader->ungroundedNumbers('You asked about 70 kg', $results, 'can I lift 70 kg?'));
    }
}
