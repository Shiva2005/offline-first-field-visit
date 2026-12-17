# Offline First Field Visit

A Flutter app for field agents to record shop visits offline. Visits are saved on the device and queued for sync when connectivity is available.

## Features

- Today's visits with synced, pending, and failed counts.
- Visit form with shop name, outcome, optional note, and optional photo.
- Local persistence with `shared_preferences` and app-local photo storage.
- Connectivity-aware sync with retry status and duplicate-submission protection.

## Run

```sh
flutter pub get
flutter run
```

## Validate

```sh
flutter analyze
flutter test
```
