# Gym Capo · mobile

The Flutter app. See the [main README](../README.md) for setup and the demo accounts.

```bash
flutter run                                   # against http://localhost:8000/api
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000/api   # a real phone
flutter test                                  # widget and logic tests
flutter test integration_test/<file> -d <simulator>   # end to end against the running API
```

`lib/features/<feature>/` holds each feature's `data/` (models and repositories), `logic/` (Cubits) and `ui/`. Shared pieces are in `lib/core/`: the HTTP client, routing, theme, the realtime connection (`core/realtime/live.dart`) and widgets like the PIN pad and ruler picker.
