<?php

namespace App\Models;

// use Illuminate\Contracts\Auth\MustVerifyEmail;
use App\Enums\Role;
use Carbon\CarbonImmutable;
use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

#[Fillable(['name', 'phone', 'pin', 'role'])]
#[Hidden(['pin', 'remember_token', 'calendar_token'])]
class User extends Authenticatable
{
    /** @use HasFactory<UserFactory> */
    use HasApiTokens, HasFactory, Notifiable;

    // The secret column is called pin, not password. Telling Laravel keeps
    // its own auth helpers working with it.
    protected $authPasswordName = 'pin';

    /** Matches the column default, so a just-created user has it too. */
    protected $attributes = ['timezone' => 'UTC', 'role' => 'member'];

    /**
     * Get the attributes that should be cast.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'pin' => 'hashed',
            'role' => Role::class,
        ];
    }

    /** @return HasOne<Profile, $this> */
    public function profile(): HasOne
    {
        return $this->hasOne(Profile::class);
    }

    /** @return HasMany<Workout, $this> */
    public function workouts(): HasMany
    {
        return $this->hasMany(Workout::class);
    }

    /** @return HasMany<WeighIn, $this> */
    public function weighIns(): HasMany
    {
        return $this->hasMany(WeighIn::class);
    }

    /** @return HasMany<DailySteps, $this> */
    public function dailySteps(): HasMany
    {
        return $this->hasMany(DailySteps::class);
    }

    /** @return HasMany<FoodEntry, $this> */
    public function foodEntries(): HasMany
    {
        return $this->hasMany(FoodEntry::class);
    }

    /** @return HasMany<BodyPhoto, $this> */
    public function bodyPhotos(): HasMany
    {
        return $this->hasMany(BodyPhoto::class);
    }

    /** @return HasMany<LifestyleChange, $this> */
    public function lifestyleChanges(): HasMany
    {
        return $this->hasMany(LifestyleChange::class);
    }

    /** @return HasMany<CoachConversation, $this> */
    public function coachConversations(): HasMany
    {
        return $this->hasMany(CoachConversation::class);
    }

    /** @return HasMany<Milestone, $this> */
    public function milestones(): HasMany
    {
        return $this->hasMany(Milestone::class);
    }

    /**
     * Midnight today where the user is. The server runs in UTC, so in Addis
     * Ababa (UTC+3) "today" starts three hours before the server's does.
     */
    public function localToday(): CarbonImmutable
    {
        return CarbonImmutable::now($this->timezone ?? 'UTC')->startOfDay();
    }

    /** @return HasMany<WeeklyReview, $this> */
    public function weeklyReviews(): HasMany
    {
        return $this->hasMany(WeeklyReview::class);
    }

    /** @return HasMany<Routine, $this> */
    public function routines(): HasMany
    {
        return $this->hasMany(Routine::class);
    }

    public function isTrainer(): bool
    {
        return $this->role === Role::Trainer;
    }

    /**
     * As a trainer: the people they coach (ended ones included).
     *
     * @return HasMany<TrainerClient, $this>
     */
    public function coaching(): HasMany
    {
        return $this->hasMany(TrainerClient::class, 'trainer_id');
    }

    /** As a member: their current trainer, if any. One at a time. */
    public function currentTrainerLink(): ?TrainerClient
    {
        return TrainerClient::query()->active()->where('client_id', $this->id)->with('trainer')->first();
    }
}
