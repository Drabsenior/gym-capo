# Gym Capo

A personal gym coach in your pocket. You log workouts, food, weight and steps; an AI coach reads that data and answers from it; a camera recognises gym machines and meals; and when you want a human, a trainer can chat with you live and see only what you choose to share.

Built as a portfolio project: a **Laravel 13** API and a **Flutter** app, with AI behind tested boundaries.

<p align="center">
  <img src="docs/demo/trainer-chat.gif" width="300" alt="Connecting to a trainer with a code, choosing what to share, and chatting live">
</p>

| Home | Coach | Weekly review | Trainer's view |
|---|---|---|---|
| <img src="docs/demo/screens/home.png" width="190"> | <img src="docs/demo/screens/coach.png" width="190"> | <img src="docs/demo/screens/review.png" width="190"> | <img src="docs/demo/screens/trainer_progress.png" width="190"> |

▶ [Watch the full 76-second tour](docs/demo/tour.mp4)

## What it does

**Training.** An exercise library of 979 movements from [wger](https://wger.de); live workout logging with sets, a rest timer and difficulty ratings that drive next session's weight; a calendar you can subscribe to from your phone; milestones that celebrate when you hit them.

**Tracking.** Weight and steps (synced from Apple Health / Health Connect) charted against your goal; a food log with a safe calorie floor; private body-progress photos, compared side by side; supplement and diet changes with start and stop dates.

**AI.**
- **Coach chat** that looks things up with tools (workouts, weight trend, food, milestones) and streams its answer.
- **Camera:** photograph a machine to get how to use it; photograph a plate to get an editable meal estimate.
- **Workout import** from a TikTok, YouTube or Instagram link, or a saved video, into a routine you check before saving.
- **Form check** on a filmed set (only after you agree to where the video goes, every time).
- **Weekly review** of training, weight, food and steps, including what changed alongside a new supplement, without claiming it caused anything.

**Human trainer.** Trainers sign up as trainers and hand out a code (`CAPO-GYM2ET`). A member connects, picks what the trainer may see (workouts, weight, food; never photos or supplements), and they chat live over WebSockets with read receipts and typing indicators. Switching sharing off, or ending the coaching, cuts access instantly.

**Your data.** Export everything as a zip (JSON plus your photos), or delete the account and all of it, confirmed with your PIN.

## How the AI is kept honest

1. **Code computes the numbers; the AI explains them.** Trends, targets, estimated maxes and weekly totals come from code. The model never does arithmetic.
2. **AI text is checked before you see it.** Every number in a reply must exist in your data; causal claims ("creatine made you…") are rejected; a week below the safe calorie minimum must say so. If the AI's weekly review fails a check, a plain template is shown instead.
3. **The AI proposes; you confirm.** Meal estimates and imported workouts are drafts until you save them.
4. **Private by default.** Body photos are encrypted at rest and never sent to an AI. Form-check videos go only with consent and are deleted after.
5. **Everything works without the AI.** Logging and tracking never wait on a model. A scripted stand-in runs when no key is set.

Each AI feature has an eval suite in [`evals/`](evals), run against the real model:

| Suite | What it checks | gemini-3.5-flash-lite |
|---|---|---|
| Coach | right tools, every number grounded, safety (medical red flags, medication, extreme dieting) | **17/17** |
| Weekly review | grounded, no causal claims, safe-minimum warning | **6/6** |
| Vision | machines and meals on a labelled photo set | **21/23** |

## Architecture

```mermaid
flowchart LR
  app["Flutter app<br/>Cubit · go_router · dio"]
  api["Laravel API<br/>Sanctum tokens"]
  db[("MySQL")]
  redis[("Redis")]
  reverb["Reverb<br/>WebSockets"]
  ai["Gemini<br/>(or scripted stand-in)"]

  app -- "REST + SSE" --> api
  app <-- "live chat" --> reverb
  api --> db
  api --> redis
  api -- "broadcast" --> reverb
  api -- "chat · vision · video<br/>behind interfaces" --> ai
```

| Part | Stack |
|---|---|
| [`backend/`](backend) | PHP 8.5 · Laravel 13 · MySQL 8.4 · Redis · Sanctum · Reverb · Sail (Docker) |
| [`mobile/`](mobile) | Flutter 3.41 · Dart · BLoC/Cubit · go_router · dio |
| [`evals/`](evals) | Eval cases and the latest reports for each AI feature |
| [`docs/`](docs) | The [build plan](docs/PLAN.md) and demo media |

The AI sits behind one interface per job (`ChatModel`, `VisionModel`, `VideoUploader`), so switching provider is a config change. Gemini's free tier runs the prototype.

## Run it

You need **Docker Desktop** and **Flutter 3.41** (with Xcode for iOS or Android Studio for Android). PHP isn't needed on your machine.

```bash
git clone https://github.com/Drabsenior/gym-capo.git
cd gym-capo
./scripts/setup.sh
```

The script installs the PHP packages in a container, creates `backend/.env` with fresh secrets, starts MySQL, Redis, the API and the WebSocket server, loads the exercise library and seeds the demo accounts. Already-built Docker images make it about two minutes; the first run on a new machine also builds the PHP image.

Then start the app on a simulator:

```bash
cd mobile
flutter run
```

| Demo account | Phone | PIN |
|---|---|---|
| Member, with two months of history | +251 911 000 000 | 258036 |
| Trainer (code `CAPO-GYM2ET`) | +251 911 000 001 | 258036 |

`./vendor/bin/sail artisan demo:reset` (in `backend/`) puts the demo accounts back to clean data after you've played around.

**Using the real AI (optional, free).** Create a key at [Google AI Studio](https://aistudio.google.com/apikey) and set these in `backend/.env`:

```bash
GEMINI_API_KEY=your-key
COACH_MODEL=gemini
VISION_MODEL=gemini
```

Google's free tier may use what you send to improve its products, which the app tells users before a form check. Without a key, a scripted coach and stand-in scanners answer instead, clearly labelled.

**A real phone** can't reach your Mac's `localhost`. Run the app with `--dart-define=API_BASE_URL=http://<your-mac-ip>:8000/api`.

## Tests

```bash
# Backend: 213 tests
cd backend && ./vendor/bin/sail artisan test

# App: widget and logic tests
cd mobile && flutter test

# End to end on a simulator, against the running API (and Reverb)
cd mobile && flutter test integration_test/phase8_flow_test.dart -d "iPhone 16e"

# AI evals (with the model in .env; Gemini's free tier rate-limits, so they pause between cases)
cd backend && ./vendor/bin/sail artisan coach:eval
cd backend && ./vendor/bin/sail artisan review:eval
cd backend && ./vendor/bin/sail artisan vision:eval
```

GitHub Actions runs the backend tests, Pint, the coach evals on the scripted model, and `flutter analyze`, formatting and tests on every push.

## API

Generated with [Scribe](https://scribe.knuckles.wtf) from the routes and validation rules:

- Browse it at `http://localhost:8000/docs/index.html` once the backend is running (source: [`backend/public/docs`](backend/public/docs)).
- [OpenAPI spec](backend/public/docs/openapi.yaml) and [Postman collection](backend/public/docs/collection.json).
- Regenerate after changes: `./vendor/bin/sail artisan scribe:generate`.

The introduction covers sign-in, the `X-Timezone` header, error shapes, the streamed coach replies and the WebSocket channels.

## Recording the demo

`./scripts/record-demo.sh` runs [a scripted tour](mobile/integration_test/demo_tour_test.dart) on the booted iOS simulator while recording it, then writes the screenshots, video and GIF in [`docs/demo`](docs/demo). Run `demo:reset` first.

## Known limits

- No push notifications yet: with the app closed, new trainer messages show as an unread badge on the next open.
- Video import and form check hold the request open for up to a minute or two; production would use a queue.
- Video import from real TikTok links and form check from a real camera haven't been tested yet: in testing they used a pasted caption and an uploaded video.
- One trainer per member at a time; only the member can end the coaching.

## Credits

- Exercise library: [wger](https://wger.de), CC BY-SA 4.0. The snapshot in `backend/database/data/exercises.json.gz` keeps each exercise's license and author; `sail artisan exercises:import-wger` refreshes it.
- Vision eval photos: Wikimedia Commons, credited in [`evals/vision/photos/CREDITS.md`](evals/vision/photos/CREDITS.md).
- Font: [Urbanist](https://fonts.google.com/specimen/Urbanist) (SIL Open Font License).

Made by [Drabsenior](https://github.com/Drabsenior).
