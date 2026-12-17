# Offline-First Field Visit App

A Flutter app for recording shop visits. Visit records are stored on the device with SharedPreferences, so they remain available after the app restarts and can be logged without an internet connection.

## Current features

- View saved visits in the visits list, including shop name, outcome, note, time and sync state.
- Add a visit with a required shop name, an outcome and an optional note.
- Store each visit locally with a unique ID and timestamp.
- Display synced and pending states. The app uses a local fake sync stub; every third sync attempt fails for demonstration. A failed attempt remains pending and can be retried.
- Retry pending visits from the visits screen. The app also tries pending visits when it loads.

## Visit outcomes

- Order placed
- Follow-up needed
- No order
- Shop closed

## Run the app

Prerequisites: Flutter SDK and an Android or iOS device, emulator or simulator.

```bash
flutter pub get
flutter run
```

## Screen Recording Link
https://drive.google.com/file/d/1JyAuWLLFwOELBHB1R598kytrG4nJuUAL/view?usp=sharing

## Local storage and sync behavior

Visits are serialized as JSON and saved in SharedPreferences. The sync endpoint is a local simulation, not a real server. When a simulated attempt succeeds, the visit is marked synced and saved again. When it fails, the visit stays stored locally in the pending state. Use Retry to try pending visits again.

## What Could Be Improved Next

 - Real Backend Integration: Replace the fake sync stub with a REST API.
 - Better Storage: Consider SQLite or HIVE as the visit history grows.
