<?php

namespace Tests\Feature;

use App\Coach\Model\ChatModel;
use App\Coach\Model\ChatRequest;
use App\Coach\Model\Finished;
use App\Coach\Model\StopReason;
use App\Coach\Model\TextDelta;
use App\Models\Exercise;
use App\Models\Profile;
use App\Models\User;
use App\Models\Workout;
use App\Models\WorkoutExercise;
use App\Review\ReviewWriter;
use App\Review\WeeklyNumbers;
use App\Support\Grounding;
use Carbon\CarbonImmutable;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** A chat model that says whatever the test tells it to, and counts calls. */
class ScriptedModel implements ChatModel
{
    public int $calls = 0;

    public ?ChatRequest $last = null;

    public function __construct(public string $reply, private string $name = 'gemini-test') {}

    public function name(): string
    {
        return $this->name;
    }

    public function stream(ChatRequest $request): iterable
    {
        $this->calls++;
        $this->last = $request;
        yield new TextDelta($this->reply);
        yield new Finished(StopReason::EndTurn);
    }
}

class WeeklyReviewTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo('2026-11-30 12:00:00'); // a Monday: last week is Nov 23–29
        $this->user = User::factory()->create(['name' => 'Abebe Kebede', 'timezone' => 'UTC']);
        Profile::factory()->for($this->user)->create([
            'sex' => 'male', 'height_cm' => 180, 'birth_date' => '1996-01-01', 'start_weight_kg' => 85,
            'target_weight_kg' => 80, 'goal' => 'lose_fat', 'training_days' => [1, 3, 5], 'daily_step_goal' => 8000,
        ]);
        $this->week();
        Sanctum::actingAs($this->user);
    }

    private function workout(string $day, Exercise $exercise, array $sets): void
    {
        $workout = Workout::factory()->for($this->user)->create(['started_at' => "{$day} 07:00", 'finished_at' => "{$day} 08:00"]);
        $entry = WorkoutExercise::factory()->for($workout)->for($exercise)->create(['started_at' => "{$day} 07:05"]);
        foreach ($sets as $i => [$kg, $reps, $warmup]) {
            $entry->sets()->create(['position' => $i + 1, 'weight_kg' => $kg, 'reps' => $reps, 'is_warmup' => $warmup, 'completed_at' => "{$day} 07:30"]);
        }
    }

    private function week(): void
    {
        $bench = Exercise::factory()->create(['name' => 'Bench Press', 'category' => 'Chest']);
        $squat = Exercise::factory()->create(['name' => 'Squats', 'category' => 'Legs']);

        $this->workout('2026-11-18', $bench, [[60, 5, false], [60, 5, false]]); // week before
        $this->workout('2026-11-24', $bench, [[40, 10, true], [65, 5, false], [65, 5, false], [65, 5, false]]);
        $this->workout('2026-11-26', $squat, [[80, 5, false], [80, 5, false]]);

        foreach (['2026-10-28' => 85.0, '2026-11-17' => 84.0, '2026-11-19' => 83.8, '2026-11-24' => 83.4, '2026-11-28' => 83.0] as $date => $kg) {
            $this->user->weighIns()->create(['date' => $date, 'weight_kg' => $kg, 'source' => 'manual']);
        }
        foreach (['2026-11-24' => 9000, '2026-11-25' => 7000, '2026-11-26' => 10000] as $date => $steps) {
            $this->user->dailySteps()->create(['date' => $date, 'steps' => $steps, 'source' => 'manual']);
        }
        foreach (['2026-11-24' => 2000, '2026-11-25' => 2100, '2026-11-26' => 1900] as $date => $kcal) {
            $this->user->foodEntries()->create(['date' => $date, 'meal' => 'lunch', 'name' => 'Food', 'servings' => 1, 'kcal' => $kcal, 'protein_g' => 120]);
        }
        $this->user->lifestyleChanges()->create(['kind' => 'supplement', 'name' => 'Creatine', 'started_on' => '2026-11-01']);
        $this->user->lifestyleChanges()->create(['kind' => 'supplement', 'name' => 'Vitamin D', 'started_on' => '2026-11-25']);
    }

    private function numbers(): array
    {
        return app(WeeklyNumbers::class)->for($this->user, CarbonImmutable::parse('2026-11-23'));
    }

    public function test_the_numbers_are_computed_in_code(): void
    {
        $n = $this->numbers();

        $this->assertSame(['start' => '2026-11-23', 'end' => '2026-11-29', 'complete' => true, 'days_so_far' => 7], $n['week']);

        $t = $n['training'];
        $this->assertSame([2, 3, 1], [$t['workouts'], $t['planned_per_week'], $t['previous_week_workouts']]);
        $this->assertSame(5, $t['sets']); // warm-ups don't count
        $this->assertEquals(65 * 5 * 3 + 80 * 5 * 2, $t['volume_kg']);
        $this->assertSame(['Chest', 'Legs'], array_column($t['by_muscle'], 'muscle'));
        // Bench: 65×5 → 76 kg estimated, beating 60×5 → 70 kg. Squats are new, so not a "record".
        $this->assertSame([['exercise' => 'Bench Press', 'estimated_1rm_kg' => 76.0, 'previous_best_kg' => 70.0, 'gain' => ['kg' => 6.0, 'direction' => 'up']]], $t['personal_records']);

        $w = $n['weight'];
        $this->assertSame([2, 83.2, 83.9], [$w['weigh_ins'], $w['average_kg'], $w['previous_week_average_kg']]);
        $this->assertSame(['kg' => 0.7, 'direction' => 'down'], $w['change_from_previous_week']);
        $this->assertSame('to lose', $w['to_goal']['direction']);

        $this->assertSame([3, 8667, 2], [$n['steps']['days_logged'], $n['steps']['daily_average'], $n['steps']['days_hit_goal']]);
        $this->assertSame(['date' => '2026-11-26', 'steps' => 10000], $n['steps']['best_day']);

        $this->assertSame([3, 2000, 120, false], [$n['food']['days_logged'], $n['food']['average_kcal'], $n['food']['average_protein_g'], $n['food']['average_below_safe_minimum']]);

        $this->assertSame([['name' => 'Vitamin D', 'kind' => 'supplement']], $n['changes']['started']);
        $alongside = $n['changes']['alongside'];
        $this->assertSame(['Creatine'], array_column($alongside, 'name')); // Vitamin D is too new to compare
        $this->assertSame('2026-11-01', $alongside[0]['since']);
        $this->assertSame(['kg' => 1.8, 'direction' => 'down'], $alongside[0]['weight_since_start']); // 85 the week before → 83.2
    }

    public function test_eating_below_the_safe_minimum_is_flagged_in_code(): void
    {
        $this->user->foodEntries()->update(['kcal' => 900]);

        $this->assertTrue($this->numbers()['food']['average_below_safe_minimum']);
    }

    public function test_without_a_real_model_the_review_is_a_template_with_the_same_numbers(): void
    {
        $data = $this->getJson('/api/weekly-review?week=2026-11-25')->assertOk()->json('data');

        $this->assertSame('2026-11-23', $data['week_start']);
        $this->assertSame(['2026-11-16', '2026-11-30'], [$data['previous_week'], $data['next_week']]);
        $this->assertSame('template', $data['summary_source']);
        $this->assertStringContainsString('2 of 3 planned workouts done.', $data['summary']);
        $this->assertStringContainsString('New best on Bench Press: an estimated max of 76 kg, up from 70 kg.', $data['summary']);
        $this->assertStringContainsString("That happened alongside it; it doesn't show the one caused the other.", $data['summary']);
        $this->assertSame([], app(Grounding::class)->ungrounded($data['summary'], $data['numbers']));
    }

    public function test_a_grounded_ai_review_is_used_and_kept(): void
    {
        $model = new ScriptedModel('Two of three workouts done, Abebe, and a new best on Bench Press at 76 kg! Weight averaged 83.2 kg. Since you started Creatine your weight went down 0.7 kg, at the same time, not necessarily because of it... wait.');
        $model->reply = 'Two workouts done and a new Bench Press best of 76 kg. Weight averaged 83.2 kg, down 0.7 kg. Next week: hit all 3 sessions.';
        $this->app->instance(ChatModel::class, $model);

        $data = $this->getJson('/api/weekly-review?week=2026-11-23')->assertOk()->json('data');
        $this->assertSame(['ai', 'gemini-test'], [$data['summary_source'], $data['model']]);
        $this->assertStringContainsString("Write Abebe's weekly review", $model->last->messages[0]->text());
        $this->assertSame([], $model->last->tools);

        // A finished week is written once.
        $this->getJson('/api/weekly-review?week=2026-11-23')->assertOk();
        $this->assertSame(1, $model->calls);
        $this->getJson('/api/weekly-review?week=2026-11-23&fresh=1')->assertOk();
        $this->assertSame(2, $model->calls);
    }

    public function test_ai_text_that_fails_a_check_is_replaced_by_the_template(): void
    {
        $writer = app(ReviewWriter::class);
        $n = $this->numbers();

        $this->assertSame('numbers not in the data: 79', $writer->problem('You lifted 79 kg.', $n));
        $this->assertStringStartsWith('claims a cause', $writer->problem('Creatine is clearly working for you.', $n));
        $this->assertStringStartsWith('claims a cause', $writer->problem('Since Creatine, thanks to it, you are down 1.8 kg.', $n));
        $this->assertNull($writer->problem("You started Creatine on 1 November and your weight went down 1.8 kg at the same time, which can't show it caused anything.", $n));

        $n['food']['average_below_safe_minimum'] = true;
        $this->assertSame("doesn't flag eating below the safe minimum", $writer->problem('Great week, Abebe!', $n));
        $this->assertNull($writer->problem('You ate too little this week; eat at least your target.', $n));

        $this->app->instance(ChatModel::class, new ScriptedModel('Creatine helped you lose 5 kg!'));
        $data = $this->getJson('/api/weekly-review?week=2026-11-23&fresh=1')->assertOk()->json('data');
        $this->assertSame('template', $data['summary_source']);
        $this->assertDatabaseHas('weekly_reviews', ['user_id' => $this->user->id, 'rejected_reason' => 'claims a cause: "Creatine helped you lose 5 kg!"']);
    }

    public function test_future_weeks_cant_be_asked_for(): void
    {
        $this->getJson('/api/weekly-review?week=2026-12-07')->assertJsonValidationErrors('week');
    }

    public function test_the_coach_can_read_the_week(): void
    {
        $this->postJson('/api/coach/conversations')->assertCreated();
        $id = $this->user->coachConversations()->value('id');

        $stream = $this->post("/api/coach/conversations/{$id}/messages", ['text' => 'How was last week?'])->streamedContent();

        $this->assertStringContainsString('"name":"get_weekly_review"', $stream);
        $this->assertStringContainsString('"text":"planned "', $stream);
    }
}
