# Gym Capo · backend

The Laravel 13 API. See the [main README](../README.md) for setup (`../scripts/setup.sh`), the architecture and the AI principles.

Day to day, from this folder:

```bash
./vendor/bin/sail up -d                  # MySQL, Redis, the API (:8000) and Reverb (:8080)
./vendor/bin/sail artisan test           # tests
./vendor/bin/sail pint                   # code style
./vendor/bin/sail artisan demo:reset     # clean demo accounts
./vendor/bin/sail artisan scribe:generate  # API docs → public/docs
```

Where things live:

| Folder | What |
|---|---|
| `app/Coach` | The AI coach: tools it can call, model providers (Gemini, scripted), evals |
| `app/Vision`, `app/Import` | Camera scans, form check, workout import |
| `app/Review` | Weekly numbers (code) and the checked AI summary |
| `app/Trainer`, `routes/channels.php` | Trainer codes, live events, channel access |
| `app/Account` | Export everything, delete everything |
| `app/Services` | Calorie targets, progression, weight trend, one-rep max: the numbers |
