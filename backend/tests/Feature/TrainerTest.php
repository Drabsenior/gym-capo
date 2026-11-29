<?php

namespace Tests\Feature;

use App\Events\CoachingUpdated;
use App\Events\TrainerMessageSent;
use App\Events\TrainerMessagesRead;
use App\Models\Exercise;
use App\Models\Profile;
use App\Models\TrainerClient;
use App\Models\User;
use App\Models\WeighIn;
use App\Models\Workout;
use App\Models\WorkoutExercise;
use App\Models\WorkoutSet;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Event;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class TrainerTest extends TestCase
{
    use RefreshDatabase;

    private User $trainer;

    private User $member;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo('2026-11-26 10:00:00'); // a Thursday
        $this->trainer = User::factory()->trainer()->create(['name' => 'Selam Bekele']);
        $this->member = User::factory()->create(['name' => 'Dawit']);
        Profile::factory()->for($this->member)->create();
    }

    private function connect(array $sharing = []): TrainerClient
    {
        Sanctum::actingAs($this->member);
        $id = $this->postJson('/api/trainer', ['code' => $this->trainer->trainer_code, 'sharing' => $sharing])
            ->assertCreated()
            ->json('coaching.id');

        return TrainerClient::findOrFail($id);
    }

    public function test_signing_up_as_a_trainer_gives_a_code_members_never_see(): void
    {
        $res = $this->postJson('/api/auth/register', [
            'name' => 'Coach Hana', 'phone' => '+251911222333', 'pin' => '482915',
            'pin_confirmation' => '482915', 'device_name' => 'test', 'role' => 'trainer',
        ])->assertCreated();

        $this->assertSame('trainer', $res->json('data.role'));
        $this->assertMatchesRegularExpression('/^CAPO-[A-Z2-9]{6}$/', $res->json('data.trainer_code'));

        Sanctum::actingAs($this->member);
        $me = $this->getJson('/api/me')->assertOk();
        $this->assertSame('member', $me->json('data.role'));
        $this->assertArrayNotHasKey('trainer_code', $me->json('data'));
    }

    public function test_a_code_is_found_however_it_is_typed(): void
    {
        Sanctum::actingAs($this->member);
        $bare = substr($this->trainer->trainer_code, 5);
        $messy = strtolower('capo '.substr($bare, 0, 3).'-'.substr($bare, 3));

        $this->postJson('/api/trainer/lookup', ['code' => $messy])
            ->assertOk()
            ->assertJsonPath('trainer.name', 'Selam Bekele');
        $this->postJson('/api/trainer/lookup', ['code' => 'CAPO-AAAAAA'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('code');
        $this->assertSame(0, TrainerClient::count()); // looking saves nothing
    }

    public function test_connecting_shares_nothing_unless_switched_on_and_only_one_trainer_at_a_time(): void
    {
        Event::fake([CoachingUpdated::class]);
        $link = $this->connect(['weight' => true]);

        $this->assertSame(['workouts' => false, 'weight' => true, 'food' => false], $link->sharing());
        Event::assertDispatched(CoachingUpdated::class, fn ($e) => $e->reason === 'started');
        $this->getJson('/api/trainer')->assertJsonPath('coaching.trainer.name', 'Selam Bekele');

        $other = User::factory()->trainer()->create();
        $this->postJson('/api/trainer', ['code' => $other->trainer_code, 'sharing' => []])
            ->assertStatus(409);
    }

    public function test_trainers_and_members_stay_on_their_own_side(): void
    {
        Sanctum::actingAs($this->trainer);
        $this->postJson('/api/trainer', ['code' => $this->trainer->trainer_code, 'sharing' => []])->assertForbidden();

        Sanctum::actingAs($this->member);
        $this->getJson('/api/clients')->assertForbidden();
    }

    public function test_messages_flow_both_ways_live_and_are_encrypted_at_rest(): void
    {
        Event::fake([TrainerMessageSent::class, TrainerMessagesRead::class, CoachingUpdated::class]);
        $link = $this->connect();

        $this->postJson("/api/coaching/{$link->id}/messages", ['body' => '  Selam! New here 👋  '])
            ->assertCreated()
            ->assertJsonPath('message.body', 'Selam! New here 👋');
        Event::assertDispatched(TrainerMessageSent::class, function (TrainerMessageSent $e) use ($link) {
            $channels = array_map(fn ($c) => $c->name, $e->broadcastOn());

            return $channels === ["private-coaching.{$link->id}", "private-users.{$this->trainer->id}"];
        });

        $raw = DB::table('trainer_messages')->value('body');
        $this->assertStringNotContainsString('Selam', $raw);

        Sanctum::actingAs($this->trainer);
        $list = $this->getJson('/api/clients')->assertOk();
        $list->assertJsonPath('clients.0.client.name', 'Dawit')
            ->assertJsonPath('clients.0.unread', 1)
            ->assertJsonPath('clients.0.last_message.from_me', false);

        $first = $this->getJson("/api/coaching/{$link->id}/messages")->json('messages.0');
        $this->postJson("/api/coaching/{$link->id}/messages", ['body' => 'Welcome Dawit. What are we chasing?'])->assertCreated();
        $this->postJson("/api/coaching/{$link->id}/read", ['up_to_id' => $first['id']])->assertNoContent();

        Event::assertDispatched(TrainerMessagesRead::class, fn ($e) => $e->readerId === $this->trainer->id && $e->upToId === $first['id']);
        $this->getJson('/api/clients')->assertJsonPath('clients.0.unread', 0);

        Sanctum::actingAs($this->member);
        $messages = $this->getJson("/api/coaching/{$link->id}/messages")->assertOk()->json('messages');
        $this->assertSame(['Selam! New here 👋', 'Welcome Dawit. What are we chasing?'], array_column($messages, 'body'));
        $this->assertNotNull($messages[0]['read_at']);
        $this->getJson('/api/trainer')->assertJsonPath('coaching.unread', 1);
    }

    public function test_someone_else_cannot_read_or_write_the_chat(): void
    {
        $link = $this->connect();
        Sanctum::actingAs(User::factory()->create());

        $this->getJson("/api/coaching/{$link->id}/messages")->assertNotFound();
        $this->postJson("/api/coaching/{$link->id}/messages", ['body' => 'hi'])->assertNotFound();
    }

    public function test_older_messages_come_a_page_at_a_time(): void
    {
        $link = $this->connect();
        foreach (range(1, 55) as $i) {
            $link->messages()->create(['sender_id' => $this->member->id, 'body' => "m{$i}"]);
        }

        $page = $this->getJson("/api/coaching/{$link->id}/messages")->assertJsonPath('has_more', true);
        $this->assertSame('m6', $page->json('messages.0.body'));
        $this->assertSame('m55', $page->json('messages.49.body'));

        $older = $this->getJson("/api/coaching/{$link->id}/messages?before={$page->json('messages.0.id')}");
        $older->assertJsonPath('has_more', false);
        $this->assertSame(['m1', 'm2', 'm3', 'm4', 'm5'], array_column($older->json('messages'), 'body'));
    }

    public function test_the_trainer_sees_only_what_the_client_shares(): void
    {
        $this->seedWeek();
        $link = $this->connect();
        Sanctum::actingAs($this->trainer);

        $nothing = $this->getJson("/api/clients/{$link->id}/progress")->assertOk()->json();
        $this->assertSame(['client', 'sharing', 'week'], array_keys($nothing));

        $link->update(['share_workouts' => true]);
        $training = $this->getJson("/api/clients/{$link->id}/progress")->json();
        $this->assertSame(1, $training['training']['workouts']);
        $this->assertSame('Bench Press', $training['recent_workouts'][0]['exercises'][0]['name']);
        $this->assertEquals(['weight_kg' => 80, 'reps' => 5], $training['recent_workouts'][0]['exercises'][0]['top_set']);
        $this->assertArrayNotHasKey('weight', $training);
        $this->assertArrayNotHasKey('food', $training);

        $link->update(['share_weight' => true, 'share_food' => true]);
        $all = $this->getJson("/api/clients/{$link->id}/progress")->json();
        $this->assertEquals(84, $all['weight']['average_kg']);
        $this->assertEquals(84, $all['weight_trend']['latest_kg']);
        $this->assertArrayHasKey('food', $all);
        // Supplements, diet changes and body photos are never shared.
        $this->assertArrayNotHasKey('changes', $all);
    }

    public function test_sharing_changes_and_ending_take_effect_at_once(): void
    {
        Event::fake([CoachingUpdated::class]);
        $link = $this->connect(['workouts' => true]);

        $this->patchJson('/api/trainer/sharing', ['workouts' => false, 'food' => true])
            ->assertOk()
            ->assertJsonPath('coaching.sharing', ['workouts' => false, 'weight' => false, 'food' => true]);
        Event::assertDispatched(CoachingUpdated::class, fn ($e) => $e->reason === 'sharing');

        $this->postJson("/api/coaching/{$link->id}/messages", ['body' => 'Thanks for everything!'])->assertCreated();
        $this->deleteJson('/api/trainer')->assertNoContent();
        Event::assertDispatched(CoachingUpdated::class, fn ($e) => $e->reason === 'ended' && $e->broadcastWith()['ended']);
        $this->getJson('/api/trainer')->assertJsonPath('coaching', null);

        Sanctum::actingAs($this->trainer);
        $this->getJson("/api/clients/{$link->id}/progress")->assertNotFound();
        $this->getJson('/api/clients')->assertJsonCount(0, 'clients');
        $this->postJson("/api/coaching/{$link->id}/messages", ['body' => 'Wait!'])->assertStatus(409);
        // The history stays readable for both.
        $this->getJson("/api/coaching/{$link->id}/messages")->assertOk()->assertJsonPath('ended', true);

        // And the member is free to connect again.
        $this->connect();
    }

    public function test_only_the_two_people_can_subscribe_to_the_live_channel(): void
    {
        config([
            'broadcasting.default' => 'reverb',
            'broadcasting.connections.reverb.key' => 'test-key',
            'broadcasting.connections.reverb.secret' => 'test-secret',
            'broadcasting.connections.reverb.app_id' => '1',
        ]);
        // Channel rules attach to the broadcaster that was the default at
        // boot (null in tests), so load them again for Reverb.
        require base_path('routes/channels.php');
        $link = TrainerClient::create(['trainer_id' => $this->trainer->id, 'client_id' => $this->member->id]);
        $auth = fn (string $channel) => $this->postJson('/api/broadcasting/auth', ['socket_id' => '123.456', 'channel_name' => $channel]);

        Sanctum::actingAs($this->member);
        $auth("private-coaching.{$link->id}")->assertOk()->assertJsonStructure(['auth']);
        $auth("private-users.{$this->member->id}")->assertOk();
        $auth("private-users.{$this->trainer->id}")->assertForbidden();

        Sanctum::actingAs(User::factory()->create());
        $auth("private-coaching.{$link->id}")->assertForbidden();

        $link->update(['ended_at' => now()]);
        Sanctum::actingAs($this->trainer);
        $auth("private-coaching.{$link->id}")->assertForbidden();
    }

    public function test_a_message_is_saved_even_when_the_live_server_is_down(): void
    {
        $link = $this->connect();
        config([
            'broadcasting.default' => 'reverb',
            'broadcasting.connections.reverb.key' => 'k',
            'broadcasting.connections.reverb.secret' => 's',
            'broadcasting.connections.reverb.app_id' => '1',
            'broadcasting.connections.reverb.options.host' => '127.0.0.1',
            'broadcasting.connections.reverb.options.port' => 1, // nothing listens here
        ]);

        $this->postJson("/api/coaching/{$link->id}/messages", ['body' => 'Still here?'])->assertCreated();
        $this->assertSame(1, $link->messages()->count());
    }

    private function seedWeek(): void
    {
        $workout = Workout::factory()->for($this->member)->create([
            'name' => 'Push day', 'started_at' => '2026-11-24 06:00:00', 'finished_at' => '2026-11-24 06:50:00',
        ]);
        $entry = WorkoutExercise::factory()->for($workout)->for(Exercise::factory()->state(['name' => 'Bench Press', 'category' => 'Chest']))->create();
        WorkoutSet::factory()->for($entry, 'workoutExercise')->create(['weight_kg' => 80, 'reps' => 5]);
        WeighIn::factory()->for($this->member)->create(['date' => '2026-11-25', 'weight_kg' => 84]);
        $this->member->foodEntries()->create([
            'date' => '2026-11-25', 'meal' => 'lunch', 'name' => 'Shiro',
            'kcal' => 600, 'protein_g' => 25, 'carbs_g' => 70, 'fat_g' => 20, 'servings' => 1,
        ]);
    }

    public function test_the_app_learns_where_the_websocket_server_is(): void
    {
        Sanctum::actingAs($this->member);
        $this->getJson('/api/realtime')->assertOk()->assertJson(['enabled' => false]);

        config(['broadcasting.default' => 'reverb', 'broadcasting.connections.reverb.key' => 'public-key']);
        $this->getJson('/api/realtime')->assertJson(['enabled' => true, 'key' => 'public-key', 'port' => 8080, 'scheme' => 'http'])
            ->assertJsonPath('host', null)
            ->assertJsonMissingPath('secret');

        // An empty REVERB_PUBLIC_HOST is "no host", not "".
        config(['broadcasting.connections.reverb.public.host' => '']);
        $this->getJson('/api/realtime')->assertJsonPath('host', null);
    }
}
