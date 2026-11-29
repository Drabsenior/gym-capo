<?php

namespace App\Account;

use App\Models\BodyPhoto;
use App\Models\TrainerClient;
use App\Models\TrainerMessage;
use App\Models\User;
use App\Models\Workout;
use App\Models\WorkoutExercise;
use App\Services\BodyPhotoStore;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Collection;
use RuntimeException;
use ZipArchive;

/**
 * Everything a user has given the app, as a zip they can keep (Principle 3):
 * one JSON file per kind of data, body photos decrypted to plain JPEGs, and
 * a README saying what is what. Built in a temp file and deleted after it's
 * sent.
 */
class AccountExport
{
    public function __construct(private BodyPhotoStore $photos) {}

    /** @return string path of the zip; the caller deletes it */
    public function build(User $user): string
    {
        $path = tempnam(sys_get_temp_dir(), 'gymcapo-export-');
        $zip = new ZipArchive;
        if ($zip->open($path, ZipArchive::OVERWRITE) !== true) {
            throw new RuntimeException('Could not create the export file.');
        }

        foreach ($this->data($user) as $name => $rows) {
            $zip->addFromString("{$name}.json", json_encode($rows, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES));
        }

        $photos = $user->bodyPhotos()->orderBy('taken_on')->get();
        $zip->addFromString('body_photos.json', json_encode($photos->map(fn (BodyPhoto $p) => [
            'file' => $this->photoName($p),
            'taken_on' => $p->taken_on?->toDateString(),
            'pose' => $p->pose?->value,
        ])->all(), JSON_PRETTY_PRINT));
        foreach ($photos as $photo) {
            $zip->addFromString('body_photos/'.$this->photoName($photo), $this->photos->read($photo->path));
        }

        $zip->addFromString('README.txt', $this->readme($user));
        $zip->close();

        return $path;
    }

    /** @return array<string, mixed> */
    public function data(User $user): array
    {
        $plain = fn (Collection $rows) => $rows->map(fn (Model $m) => collect($m->toArray())
            ->except(['user_id'])->all())->values()->all();

        return [
            'account' => [
                'name' => $user->name,
                'phone' => $user->phone,
                'role' => $user->role->value,
                'timezone' => $user->timezone,
                'joined' => $user->created_at?->toIso8601String(),
                'profile' => $user->profile ? collect($user->profile->toArray())->except(['id', 'user_id'])->all() : null,
            ],
            'workouts' => $user->workouts()->with(['workoutExercises.exercise', 'workoutExercises.sets'])
                ->orderBy('started_at')->get()
                ->map(fn (Workout $w) => [
                    'name' => $w->name,
                    'started_at' => $w->started_at?->toIso8601String(),
                    'finished_at' => $w->finished_at?->toIso8601String(),
                    'exercises' => $w->workoutExercises->map(fn (WorkoutExercise $e) => [
                        'exercise' => $e->exercise->name,
                        'difficulty' => $e->difficulty?->value,
                        'sets' => $e->sets->map(fn ($s) => [
                            'weight_kg' => (float) $s->weight_kg,
                            'reps' => $s->reps,
                            'warmup' => (bool) $s->is_warmup,
                        ])->all(),
                    ])->all(),
                ])->all(),
            'weigh_ins' => $plain($user->weighIns()->orderBy('date')->get()),
            'steps' => $plain($user->dailySteps()->orderBy('date')->get()),
            'food_log' => $plain($user->foodEntries()->orderBy('date')->get()),
            'supplements_and_diet' => $plain($user->lifestyleChanges()->orderBy('started_on')->get()),
            'milestones' => $plain($user->milestones()->get()),
            'routines' => $plain($user->routines()->with('exercises.exercise')->get()),
            'weekly_reviews' => $plain($user->weeklyReviews()->orderBy('week_start')->get()),
            'ai_coach_chats' => $plain($user->coachConversations()->with('messages')->get()),
            'trainer_chats' => TrainerClient::query()
                ->where(fn ($q) => $q->where('client_id', $user->id)->orWhere('trainer_id', $user->id))
                ->with(['trainer', 'client', 'messages'])->get()
                ->map(fn (TrainerClient $l) => [
                    'trainer' => $l->trainer->name,
                    'client' => $l->client->name,
                    'sharing' => $l->sharing(),
                    'started' => $l->created_at->toIso8601String(),
                    'ended' => $l->ended_at?->toIso8601String(),
                    'messages' => $l->messages->map(fn (TrainerMessage $m) => [
                        'from' => $m->sender_id === $l->trainer_id ? $l->trainer->name : $l->client->name,
                        'body' => $m->body,
                        'sent_at' => $m->created_at->toIso8601String(),
                    ])->all(),
                ])->all(),
        ];
    }

    private function photoName(BodyPhoto $p): string
    {
        return ($p->taken_on?->toDateString() ?? 'photo').'-'.($p->pose?->value ?? 'photo').'-'.$p->id.'.jpg';
    }

    private function readme(User $user): string
    {
        $when = now()->setTimezone($user->timezone ?? 'UTC')->toDayDateTimeString();

        return <<<TXT
        Gym Capo export for {$user->name}, made {$when}.

        Every file is plain JSON (open it in any text editor) except the body
        photos, which are ordinary JPEGs. Dates are your local days; times are
        ISO 8601 with their offset.

        account.json               your account and profile
        workouts.json              every workout, exercise and set
        weigh_ins.json, steps.json daily trackers
        food_log.json              everything you logged to eat
        supplements_and_diet.json  supplement and diet changes
        milestones.json            goals and when you reached them
        routines.json              saved routines (imported workouts)
        weekly_reviews.json        weekly numbers and summaries
        ai_coach_chats.json        your chats with the AI coach
        trainer_chats.json         chats with a human trainer
        body_photos/               your progress photos, decrypted

        Keep this somewhere safe: it is your health data, unencrypted.
        TXT;
    }
}
